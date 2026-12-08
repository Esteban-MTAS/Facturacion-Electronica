import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../data/models/invoice_request.dart';
import '../domain/entities/invoice_draft.dart';
import '../domain/entities/invoice_line.dart';
import '../domain/entities/invoice_totals.dart';
import '../domain/entities/invoice_type.dart';
import '../domain/services/invoice_calculator.dart';
import '../domain/services/invoice_reconciliation.dart';
import '../domain/services/invoice_validator.dart';
import 'invoice_providers.dart';

enum ApiCheckStatus {
  /// Faltan productos: no hay nada que calcular.
  idle,

  /// Hubo cambios; el cálculo se pedirá en un momento.
  waiting,
  loading,
  ready,
  failure,
}

/// Comprobación de los totales con `POST /facturas/calcular`.
class ApiCheck {
  final ApiCheckStatus status;

  /// Resultado de la API para el estado actual del formulario.
  final InvoiceCalculation? calculation;
  final ApiException? failure;

  const ApiCheck({
    this.status = ApiCheckStatus.idle,
    this.calculation,
    this.failure,
  });

  bool get isBusy =>
      status == ApiCheckStatus.waiting || status == ApiCheckStatus.loading;
}

class InvoiceFormState {
  final InvoiceDraft draft;
  final ApiCheck check;

  /// Totales del teléfono (siempre al día).
  final InvoiceTotals totals;

  /// Lo que falta para poder emitir, según las reglas del formulario.
  final List<InvoiceIssue> issues;

  InvoiceFormState({required this.draft, this.check = const ApiCheck()})
    : totals = InvoiceCalculator.totals(draft.lines),
      issues = InvoiceValidator.issues(draft);

  /// Diferencias con la API (vacía si coinciden o si aún no hay cálculo).
  List<TotalsDifference> get differences {
    final calculation = check.calculation;
    if (check.status != ApiCheckStatus.ready || calculation == null) {
      return const [];
    }

    return InvoiceReconciliation.compare(totals, calculation.totals);
  }

  /// El formulario está completo y la API confirmó los totales: lo que
  /// necesita la emisión (FAC-003), además de la ubicación.
  bool get readyToIssue =>
      issues.isEmpty &&
      check.status == ApiCheckStatus.ready &&
      (check.calculation?.validaParaEmitir ?? false);

  InvoiceFormState copyWith({InvoiceDraft? draft, ApiCheck? check}) {
    return InvoiceFormState(
      draft: draft ?? this.draft,
      check: check ?? this.check,
    );
  }
}

/// Formulario de una factura nueva (FAC-001).
///
/// - Los totales del teléfono se recalculan con cada cambio.
/// - Tras cada cambio que afecta al cálculo (tipo, RNC válido o productos),
///   se espera [invoiceCalculationDelayProvider] y se pide el cálculo a la
///   API. Las respuestas de un estado anterior del formulario se descartan.
/// - Sin reintentos automáticos: tras un error, «Reintentar» o el siguiente
///   cambio. Tras un HTTP 429 el cliente compartido bloquea las solicitudes
///   hasta que vence `Retry-After`.
/// - Es `autoDispose`: la factura no queda en memoria al salir.
final invoiceFormControllerProvider =
    NotifierProvider.autoDispose<InvoiceFormController, InvoiceFormState>(
      InvoiceFormController.new,
    );

class InvoiceFormController extends Notifier<InvoiceFormState> {
  Timer? _timer;
  int _nextLineId = 1;

  /// Cuerpo de la última solicitud de cálculo que corresponde al formulario.
  String? _requestKey;
  bool _inFlight = false;

  @override
  InvoiceFormState build() {
    ref.onDispose(() => _timer?.cancel());
    return InvoiceFormState(draft: const InvoiceDraft());
  }

  // Cliente y tipo.

  void setType(InvoiceType type) => _update(state.draft.copyWith(type: type));

  void setRnc(String value) => _update(state.draft.copyWith(rnc: value));

  void setRazonSocial(String value) =>
      _update(state.draft.copyWith(razonSocial: value));

  void setDireccion(String value) =>
      _update(state.draft.copyWith(direccion: value));

  /// Copia los datos de un cliente del catálogo (FAC-001 parte 2). Los
  /// campos siguen siendo editables.
  void applyClient({
    required String rnc,
    required String razonSocial,
    required String direccion,
  }) {
    _update(
      state.draft.copyWith(
        rnc: rnc,
        razonSocial: razonSocial,
        direccion: direccion,
      ),
    );
  }

  // Pago.

  void setTipoPago(int code) => _update(state.draft.copyWith(tipoPago: code));

  void setFormaPago(int code) => _update(state.draft.copyWith(formaPago: code));

  void setNotas(String value) => _update(state.draft.copyWith(notas: value));

  // Productos.

  void addLine(InvoiceLine line) {
    final added = line.copyWith(id: _nextLineId++);
    _update(state.draft.copyWith(lines: [...state.draft.lines, added]));
  }

  void updateLine(InvoiceLine line) {
    _update(
      state.draft.copyWith(
        lines: [
          for (final current in state.draft.lines)
            current.id == line.id ? line : current,
        ],
      ),
    );
  }

  void removeLine(int id) {
    _update(
      state.draft.copyWith(
        lines: [
          for (final line in state.draft.lines)
            if (line.id != id) line,
        ],
      ),
    );
  }

  /// Pide el cálculo de inmediato (botón «Reintentar»).
  void recalculate() {
    if (_requestKey == null) return;

    _timer?.cancel();
    _send();
  }

  void _update(InvoiceDraft draft) {
    state = state.copyWith(draft: draft);

    // Los cambios que no alteran el cálculo (razón social, pago, notas…) no
    // generan solicitudes.
    final key = _calculationKey(draft);
    if (key == _requestKey) return;

    _requestKey = key;
    _timer?.cancel();

    if (key == null) {
      state = state.copyWith(check: const ApiCheck());
      return;
    }

    state = state.copyWith(
      check: const ApiCheck(status: ApiCheckStatus.waiting),
    );
    _timer = Timer(ref.read(invoiceCalculationDelayProvider), _send);
  }

  /// Cuerpo de `POST /facturas/calcular`, o `null` si no hay nada válido
  /// que calcular (sin productos o con alguno inválido).
  String? _calculationKey(InvoiceDraft draft) {
    if (draft.lines.isEmpty ||
        draft.lines.any((line) => InvoiceValidator.lineError(line) != null)) {
      return null;
    }

    return jsonEncode(InvoiceRequest.calculation(draft));
  }

  Future<void> _send() async {
    // Si ya hay una solicitud, al terminar se comprueba si el formulario
    // cambió y se pide de nuevo.
    if (_inFlight) return;

    final key = _requestKey;
    if (key == null) return;

    _inFlight = true;
    state = state.copyWith(
      check: const ApiCheck(status: ApiCheckStatus.loading),
    );

    ApiCheck result;

    try {
      final calculation = await ref
          .read(invoiceRepositoryProvider)
          .calculate(state.draft);
      result = ApiCheck(status: ApiCheckStatus.ready, calculation: calculation);
    } on ApiException catch (error) {
      result = ApiCheck(status: ApiCheckStatus.failure, failure: error);
    } catch (_) {
      result = const ApiCheck(
        status: ApiCheckStatus.failure,
        failure: ApiException(
          message: 'No se pudo calcular la factura con la API.',
          code: 'UNKNOWN',
        ),
      );
    }

    _inFlight = false;
    if (!ref.mounted) return;

    if (key != _requestKey) {
      // El formulario cambió durante la solicitud: el resultado ya no sirve.
      // Si la espera del cambio ya terminó, se pide el cálculo nuevo.
      if (_requestKey != null && !(_timer?.isActive ?? false)) _send();
      return;
    }

    state = state.copyWith(check: result);
  }
}
