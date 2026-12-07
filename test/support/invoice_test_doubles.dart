// Dobles de prueba del formulario de factura (FAC-001).
//
// Ninguno llama a la API: los catálogos y los cálculos salen de memoria.

import 'dart:async';

import 'package:flutter_riverpod/misc.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_providers.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_catalogs.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_line.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_totals.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/repositories/invoice_repository.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_calculator.dart';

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
}

class InvoiceTestDoubles {
  final FakeInvoiceRepository repository;

  /// Espera antes del cálculo (la real es de 800 ms).
  final Duration delay;

  InvoiceTestDoubles({
    FakeInvoiceRepository? repository,
    this.delay = const Duration(milliseconds: 10),
  }) : repository = repository ?? FakeInvoiceRepository();

  List<Override> get overrides => [
    invoiceRepositoryProvider.overrideWithValue(repository),
    invoiceCalculationDelayProvider.overrideWithValue(delay),
  ];
}
