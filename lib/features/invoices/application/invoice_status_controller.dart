import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../domain/entities/issued_invoice.dart';
import 'invoice_providers.dart';

/// Pausa entre consultas de estado. El contrato indica que consultar cada
/// 3 s está dentro del límite de uso. Las pruebas la reducen.
final invoiceStatusIntervalProvider = Provider<Duration>((ref) {
  return const Duration(seconds: 3);
});

class InvoiceStatusState {
  /// Máximo de consultas automáticas (unos 2 minutos con 3 s).
  static const maxChecks = 40;

  final IssuedInvoice invoice;
  final bool polling;
  final int checks;
  final ApiException? failure;
  final String? nombreEstado;
  final String? sugerencia;

  const InvoiceStatusState({
    required this.invoice,
    this.polling = false,
    this.checks = 0,
    this.failure,
    this.nombreEstado,
    this.sugerencia,
  });

  /// Se dejó de consultar sin respuesta final de la DGII.
  bool get stoppedWithoutAnswer =>
      !polling && failure == null && !invoice.estado.isFinal;
}

/// Estado DGII de una factura recién emitida (FAC-003).
///
/// Si la factura no tiene un estado final, consulta `GET
/// /facturas/{id}/estado` cada [invoiceStatusIntervalProvider] hasta
/// `es_final`, hasta [InvoiceStatusState.maxChecks] veces o hasta que se
/// salga de la pantalla. Ante un error deja de consultar: no reintenta en
/// bucle; el usuario puede pulsar «Consultar de nuevo».
final invoiceStatusControllerProvider = NotifierProvider.autoDispose
    .family<InvoiceStatusController, InvoiceStatusState, IssuedInvoice>(
      InvoiceStatusController.new,
    );

class InvoiceStatusController extends Notifier<InvoiceStatusState> {
  final IssuedInvoice initial;
  Timer? _timer;
  bool _inFlight = false;

  InvoiceStatusController(this.initial);

  @override
  InvoiceStatusState build() {
    ref.onDispose(() => _timer?.cancel());

    final polling = !initial.estado.isFinal;
    if (polling) _schedule();

    return InvoiceStatusState(invoice: initial, polling: polling);
  }

  /// Consulta manual («Consultar de nuevo»): reinicia el contador.
  Future<void> checkNow() async {
    if (_inFlight || state.invoice.estado.isFinal) return;

    _timer?.cancel();
    state = InvoiceStatusState(
      invoice: state.invoice,
      polling: true,
      nombreEstado: state.nombreEstado,
      sugerencia: state.sugerencia,
    );
    await _check();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(ref.read(invoiceStatusIntervalProvider), _check);
  }

  Future<void> _check() async {
    if (_inFlight) return;
    _inFlight = true;

    try {
      final result = await ref
          .read(invoiceRepositoryProvider)
          .checkStatus(state.invoice.id);
      if (!ref.mounted) return;

      final invoice = state.invoice.withStatus(result);
      final checks = state.checks + 1;
      final keepPolling =
          !result.esFinal &&
          !invoice.estado.isFinal &&
          checks < InvoiceStatusState.maxChecks;

      state = InvoiceStatusState(
        invoice: invoice,
        polling: keepPolling,
        checks: checks,
        nombreEstado: result.nombreEstado,
        sugerencia: result.sugerencia,
      );

      if (keepPolling) _schedule();
    } on ApiException catch (error) {
      if (ref.mounted) _stop(error);
    } catch (_) {
      if (ref.mounted) {
        _stop(
          const ApiException(
            message: 'No se pudo consultar el estado en la DGII.',
            code: 'UNKNOWN',
          ),
        );
      }
    } finally {
      _inFlight = false;
    }
  }

  void _stop(ApiException error) {
    state = InvoiceStatusState(
      invoice: state.invoice,
      checks: state.checks,
      failure: error,
      nombreEstado: state.nombreEstado,
      sugerencia: state.sugerencia,
    );
  }
}
