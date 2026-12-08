// Dobles de prueba del formulario (FAC-001) y de la emisión (FAC-003).
//
// Ninguno llama a la API: catálogos, cálculos, emisiones y estados salen de
// memoria.

import 'dart:async';

import 'package:flutter_riverpod/misc.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_issue_controller.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_providers.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_status_controller.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_catalogs.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_line.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_totals.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/repositories/invoice_repository.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_calculator.dart';
import 'package:facturacion_electronica/features/location/domain/entities/geo_location.dart';

/// Catálogos con los mismos datos que devolvió `GET /catalogos`.
const fakeCatalogs = InvoiceCatalogs(
  types: [
    InvoiceTypeInfo(
      InvoiceType.creditoFiscal,
      'Factura de Crédito Fiscal',
      'Ventas a empresas (requiere RNC). POST /facturas',
    ),
    InvoiceTypeInfo(
      InvoiceType.consumo,
      'Factura de Consumo',
      'Consumidor final (receptor opcional). POST /facturas',
    ),
  ],
  tiposPago: [CatalogOption(1, 'Contado'), CatalogOption(2, 'Crédito')],
  formasPago: [
    CatalogOption(1, 'Efectivo'),
    CatalogOption(2, 'Cheques/Transferencias/Depósito'),
    CatalogOption(3, 'Tarjeta de Débito'),
    CatalogOption(4, 'Tarjeta de Crédito'),
  ],
  tasasItbis: [
    CatalogOption(18, 'ITBIS 18% (estándar)'),
    CatalogOption(16, 'ITBIS 16% (reducido)'),
    CatalogOption(0, 'Exento de ITBIS'),
  ],
  bienServicio: [
    CatalogOption(1, 'Bien (producto)'),
    CatalogOption(2, 'Servicio'),
  ],
);

InvoiceLine fakeLine({
  int id = 0,
  String descripcion = 'Refresco',
  int quantity = 200,
  int unitPrice = 5000,
  int itbisRate = 18,
  int discount = 0,
  ItemKind kind = ItemKind.bien,
}) {
  return InvoiceLine(
    id: id,
    descripcion: descripcion,
    quantity: quantity,
    unitPrice: unitPrice,
    itbisRate: itbisRate,
    discount: discount,
    kind: kind,
  );
}

/// Cálculo de la API simulado: las mismas reglas del teléfono, salvo que la
/// prueba indique otro resultado.
InvoiceCalculation fakeCalculation(
  InvoiceDraft draft, {
  int totalOffset = 0,
  bool? valida,
  List<String> avisos = const [],
}) {
  final totals = InvoiceCalculator.totals(draft.lines);

  return InvoiceCalculation(
    totals: InvoiceTotals(
      lines: totals.lines,
      descuentos: totals.descuentos,
      gravado18: totals.gravado18,
      gravado16: totals.gravado16,
      exento: totals.exento,
      subtotal: totals.subtotal,
      itbis18: totals.itbis18,
      itbis16: totals.itbis16,
      totalItbis: totals.totalItbis,
      total: totals.total + totalOffset,
    ),
    envioDgii: draft.type == InvoiceType.consumo
        ? 'RFCE (resumen factura consumo)'
        : 'e-CF completo',
    validaParaEmitir: valida ?? avisos.isEmpty,
    avisos: avisos,
  );
}

/// Factura emitida simulada (NCF ficticio).
IssuedInvoice fakeIssuedInvoice({
  String id = 'fac-1',
  String uid = 'uid-simulado',
  String tipoEcf = '32',
  DgiiStatus estado = DgiiStatus.aceptado,
  int total = 11800,
  String? mensajeDgii,
}) {
  return IssuedInvoice(
    id: id,
    uid: uid,
    ncf: 'E${tipoEcf}0000000001',
    tipoEcf: tipoEcf,
    tipoNombre: tipoEcf == '31'
        ? 'Factura de Crédito Fiscal'
        : 'Factura de Consumo',
    subtotal: 10000,
    totalItbis: 1800,
    total: total,
    estado: estado,
    mensajeDgii: mensajeDgii,
  );
}

InvoiceStatusCheck fakeStatusCheck(
  DgiiStatus estado, {
  String ncf = 'E310000000001',
  String? mensajeDgii,
  String? sugerencia,
}) {
  return InvoiceStatusCheck(
    ncf: ncf,
    estado: estado,
    nombreEstado: estado.label,
    esFinal: estado.isFinal,
    mensajeDgii: mensajeDgii,
    sugerencia: sugerencia,
  );
}

/// Una emisión registrada por [FakeInvoiceRepository].
class IssueCall {
  final InvoiceDraft draft;
  final GeoLocation location;
  final String uid;

  const IssueCall(this.draft, this.location, this.uid);
}

class FakeInvoiceRepository implements InvoiceRepository {
  InvoiceCatalogs catalogs = fakeCatalogs;
  ApiException? catalogsFailure;
  int catalogCalls = 0;

  /// Respuesta de cada cálculo. Por defecto, la de [fakeCalculation].
  InvoiceCalculation Function(InvoiceDraft draft) onCalculate = fakeCalculation;
  ApiException? calculateFailure;

  /// Si existe, cada cálculo espera a que se complete.
  Completer<void>? calculateGate;

  final List<InvoiceDraft> calculated = [];

  /// Respuesta de cada emisión. Por defecto, una 32 aceptada.
  IssuedInvoice Function(IssueCall call) onIssue = (call) =>
      fakeIssuedInvoice(uid: call.uid, tipoEcf: call.draft.type.code);
  ApiException? issueFailure;

  /// Si existe, cada emisión espera a que se complete.
  Completer<void>? issueGate;
  final List<IssueCall> issued = [];

  /// Respuestas de estado en orden; la última se repite.
  List<Object> statusResults = [fakeStatusCheck(DgiiStatus.aceptado)];
  final List<String> statusChecks = [];

  @override
  Future<InvoiceCatalogs> fetchCatalogs() async {
    catalogCalls++;

    final failure = catalogsFailure;
    if (failure != null) throw failure;

    return catalogs;
  }

  @override
  Future<InvoiceCalculation> calculate(InvoiceDraft draft) async {
    calculated.add(draft);

    final gate = calculateGate;
    if (gate != null) await gate.future;

    final failure = calculateFailure;
    if (failure != null) throw failure;

    return onCalculate(draft);
  }

  @override
  Future<IssuedInvoice> issue(
    InvoiceDraft draft, {
    required GeoLocation location,
    required String uid,
  }) async {
    final call = IssueCall(draft, location, uid);
    issued.add(call);

    final gate = issueGate;
    if (gate != null) await gate.future;

    final failure = issueFailure;
    if (failure != null) throw failure;

    return onIssue(call);
  }

  @override
  Future<InvoiceStatusCheck> checkStatus(String id) async {
    final index = statusChecks.length < statusResults.length
        ? statusChecks.length
        : statusResults.length - 1;
    statusChecks.add(id);

    final result = statusResults[index];
    if (result is ApiException) throw result;
    return result as InvoiceStatusCheck;
  }
}

class InvoiceTestDoubles {
  final FakeInvoiceRepository repository;

  /// Espera antes del cálculo (la real es de 800 ms).
  final Duration delay;

  /// Pausa entre consultas de estado (la real es de 3 s).
  final Duration statusInterval;

  int _uids = 0;

  InvoiceTestDoubles({
    FakeInvoiceRepository? repository,
    this.delay = const Duration(milliseconds: 10),
    this.statusInterval = const Duration(milliseconds: 10),
  }) : repository = repository ?? FakeInvoiceRepository();

  List<Override> get overrides => [
    invoiceRepositoryProvider.overrideWithValue(repository),
    invoiceCalculationDelayProvider.overrideWithValue(delay),
    invoiceStatusIntervalProvider.overrideWithValue(statusInterval),
    invoiceUidGeneratorProvider.overrideWithValue(() => 'uid-${++_uids}'),
  ];
}
