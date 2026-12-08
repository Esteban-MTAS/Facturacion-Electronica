import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../location/application/location_controller.dart';
import '../data/models/invoice_request.dart';
import '../domain/entities/issued_invoice.dart';
import 'invoice_form_controller.dart';
import 'invoice_providers.dart';

enum IssuePhase {
  idle,

  /// Obteniendo la ubicación real justo antes de enviar.
  locating,

  /// `POST /facturas` en curso.
  sending,
  issued,
  failure,
}

class InvoiceIssueState {
  final IssuePhase phase;
  final IssuedInvoice? invoice;
  final ApiException? failure;

  /// La factura no se envió porque no hubo ubicación (ver la tarjeta de
  /// ubicación del formulario).
  final bool locationMissing;

  const InvoiceIssueState({
    this.phase = IssuePhase.idle,
    this.invoice,
    this.failure,
    this.locationMissing = false,
  });

  bool get isBusy =>
      phase == IssuePhase.locating || phase == IssuePhase.sending;
}

/// Genera el `uid` de idempotencia (máx. 40 caracteres en el contrato).
/// Las pruebas lo sustituyen por uno fijo.
final invoiceUidGeneratorProvider = Provider<String Function()>((ref) {
  return _randomUid;
});

String _randomUid() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// Emisión de la factura del formulario (FAC-003).
///
/// - Solo emite si el formulario está listo ([InvoiceFormState.readyToIssue]).
/// - Obtiene la ubicación con `obtain()` justo antes de enviar y no envía
///   nada si no la hay.
/// - El `uid` se conserva mientras la factura no cambie: si un envío falla
///   (por ejemplo, se corta la red tras llegar al servidor), «Emitir» de
///   nuevo no crea un duplicado. Si cambia la factura, cambia el `uid`.
/// - Sin reintentos automáticos: una emisión consume un NCF y cuenta en el
///   límite de 10 por minuto.
final invoiceIssueControllerProvider =
    NotifierProvider.autoDispose<InvoiceIssueController, InvoiceIssueState>(
      InvoiceIssueController.new,
    );

class InvoiceIssueController extends Notifier<InvoiceIssueState> {
  String? _uid;
  String? _uidKey;

  @override
  InvoiceIssueState build() => const InvoiceIssueState();

  /// `uid` actual (solo para las pruebas).
  String? get uid => _uid;

  /// Emite la factura. Devuelve la factura emitida o `null` si no se envió
  /// o falló (el motivo queda en el estado).
  Future<IssuedInvoice?> issue() async {
    if (state.isBusy) return null;
    if (state.phase == IssuePhase.issued) return state.invoice;

    final form = ref.read(invoiceFormControllerProvider);
    if (!form.readyToIssue) return null;

    final draft = form.draft;
    final key = jsonEncode(InvoiceRequest.issue(draft));
    if (key != _uidKey) {
      _uidKey = key;
      _uid = ref.read(invoiceUidGeneratorProvider)();
    }
    final uid = _uid!;

    state = const InvoiceIssueState(phase: IssuePhase.locating);
    final location = await ref
        .read(locationControllerProvider.notifier)
        .obtain();
    if (!ref.mounted) return null;

    if (location == null) {
      state = const InvoiceIssueState(
        phase: IssuePhase.failure,
        locationMissing: true,
      );
      return null;
    }

    state = const InvoiceIssueState(phase: IssuePhase.sending);

    ApiException failure;
    try {
      final invoice = await ref
          .read(invoiceRepositoryProvider)
          .issue(draft, location: location, uid: uid);
      if (ref.mounted) {
        state = InvoiceIssueState(phase: IssuePhase.issued, invoice: invoice);
      }
      return invoice;
    } on ApiException catch (error) {
      failure = error;
    } catch (_) {
      failure = const ApiException(
        message: 'No se pudo emitir la factura.',
        code: 'UNKNOWN',
      );
    }

    if (ref.mounted) {
      state = InvoiceIssueState(phase: IssuePhase.failure, failure: failure);
    }
    return null;
  }
}
