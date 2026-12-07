// FAC-001: lectura real de `GET /catalogos` y `POST /facturas/calcular`
// (dos solicitudes). `calcular` no llega a la DGII ni consume NCF.
//
// Solo se ejecuta con la variable de entorno API_TEST_MATRICULA. No muestra
// la matrícula: solo los códigos HTTP y los montos del cálculo.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/invoices/data/datasources/invoice_remote_data_source.dart';
import 'package:facturacion_electronica/features/invoices/data/repositories/invoice_repository_impl.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_calculator.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_reconciliation.dart';

import '../../../support/invoice_test_doubles.dart';

void main() {
  final matricula = Platform.environment['API_TEST_MATRICULA'] ?? '';

  test(
    'Catálogos y cálculo reales coinciden con el cálculo del teléfono',
    () async {
      final dio = ApiClient.create(
        getMatricula: () => matricula,
        getToken: () => null,
        log: (message) => debugPrint(message),
      );
      addTearDown(() => dio.close(force: true));

      final repository = InvoiceRepositoryImpl(InvoiceRemoteDataSource(dio));

      final catalogs = await repository.fetchCatalogs();
      debugPrint(
        'Catálogos: ${catalogs.types.length} tipos, '
        '${catalogs.formasPago.length} formas de pago, '
        'tasas ${catalogs.tasasItbis.map((o) => o.code).toList()}',
      );
      expect(catalogs.types.map((info) => info.type), InvoiceType.values);

      // Tres tasas, cantidades con decimales, descuentos y un servicio.
      final draft = InvoiceDraft(
        lines: [
          fakeLine(descripcion: 'Prueba A', quantity: 300, unitPrice: 3333),
          fakeLine(
            descripcion: 'Prueba B',
            quantity: 100,
            unitPrice: 4000,
            itbisRate: 0,
            discount: 500,
          ),
          fakeLine(
            descripcion: 'Prueba C',
            quantity: 250,
            unitPrice: 1001,
            itbisRate: 16,
            discount: 150,
            kind: ItemKind.servicio,
          ),
        ],
      );

      final calculation = await repository.calculate(draft);
      final local = InvoiceCalculator.totals(draft.lines);
      final differences = InvoiceReconciliation.compare(
        local,
        calculation.totals,
      );

      debugPrint(
        'API: subtotal ${calculation.totals.subtotal}, '
        'ITBIS ${calculation.totals.totalItbis}, '
        'total ${calculation.totals.total} (centavos); '
        'envío «${calculation.envioDgii}»; '
        'válida ${calculation.validaParaEmitir}; avisos ${calculation.avisos}',
      );
      debugPrint('Diferencias con el teléfono: $differences');

      expect(differences, isEmpty);
      expect(calculation.validaParaEmitir, isTrue);
    },
    skip: matricula.isEmpty ? 'Prueba real no habilitada.' : false,
  );
}
