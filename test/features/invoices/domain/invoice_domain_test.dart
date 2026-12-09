// FAC-001: reglas del formulario y cálculo de los totales.
//
// Los casos de cálculo reproducen respuestas reales de
// `POST /facturas/calcular` del 7 de diciembre de 2026.

import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/invoices/domain/decimal_amount.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_line.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_totals.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_calculator.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_reconciliation.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_validator.dart';

import '../../../support/invoice_test_doubles.dart';

void main() {
  group('DecimalAmount', () {
    test('lee punto o coma decimal, hasta 2 decimales', () {
      expect(DecimalAmount.parse('2'), 200);
      expect(DecimalAmount.parse('2.5'), 250);
      expect(DecimalAmount.parse('2,5'), 250);
      expect(DecimalAmount.parse(' 10.01 '), 1001);
      expect(DecimalAmount.parse('.5'), 50);
      expect(DecimalAmount.parse('12.'), 1200);
      expect(DecimalAmount.parse('0'), 0);
    });

    test('rechaza signos, miles, letras y más de 2 decimales', () {
      for (final text in [
        '',
        '-1',
        '+1',
        '1,234.50',
        '1.2.3',
        'abc',
        '1e3',
        '0.125',
        '1 000',
        '9999999999999',
      ]) {
        expect(DecimalAmount.parse(text), isNull, reason: text);
      }

      expect(DecimalAmount.hasTooManyDecimals('0.125'), isTrue);
      expect(DecimalAmount.hasTooManyDecimals('0,12'), isFalse);
    });

    test('formatea montos y cantidades', () {
      expect(DecimalAmount.money(0), 'RD\$ 0.00');
      expect(DecimalAmount.money(18028), 'RD\$ 180.28');
      expect(DecimalAmount.money(35400000), 'RD\$ 354,000.00');
      expect(DecimalAmount.quantity(250), '2.5');
      expect(DecimalAmount.quantity(100000), '1,000');
      expect(DecimalAmount.toInput(1001), '10.01');
      expect(DecimalAmount.toInput(250), '2.5');
      expect(DecimalAmount.toInput(5000), '50');
    });

    test('convierte para la API y desde la API', () {
      expect(DecimalAmount.toNumber(250), 2.5);
      expect(DecimalAmount.toNumber(5000), 50);
      expect(DecimalAmount.toNumber(5000), isA<int>());
      expect(DecimalAmount.fromNumber(180.28), 18028);
      expect(DecimalAmount.fromNumber(0.1 + 0.2), 30);
    });
  });

  group('InvoiceCalculator (respuestas reales de la API)', () {
    test('32 con tres tasas, decimales y descuentos', () {
      final totals = InvoiceCalculator.totals([
        fakeLine(descripcion: 'A', quantity: 300, unitPrice: 3333),
        fakeLine(
          descripcion: 'B',
          quantity: 100,
          unitPrice: 4000,
          itbisRate: 0,
          discount: 500,
        ),
        fakeLine(
          descripcion: 'C',
          quantity: 250,
          unitPrice: 1001,
          itbisRate: 16,
          discount: 150,
        ),
      ]);

      // API: 99.99/18.00, 35.00/0.00, 23.53/3.76.
      expect(totals.lines, const [
        LineTotals(subtotal: 9999, itbis: 1800),
        LineTotals(subtotal: 3500, itbis: 0),
        LineTotals(subtotal: 2353, itbis: 376),
      ]);
      expect(totals.descuentos, 650);
      expect(totals.gravado18, 9999);
      expect(totals.gravado16, 2353);
      expect(totals.exento, 3500);
      expect(totals.subtotal, 15852);
      expect(totals.itbis18, 1800);
      expect(totals.itbis16, 376);
      expect(totals.totalItbis, 2176);
      expect(totals.total, 18028);
    });

    test('el ITBIS sale del subtotal ya redondeado', () {
      // 0.5 × 0.05 = 0.025 → 0.03; ITBIS 0.03 × 18 % = 0.0054 → 0.01
      // (con el subtotal sin redondear daría 0.00). La API devolvió 0.01.
      final line = InvoiceCalculator.line(fakeLine(quantity: 50, unitPrice: 5));

      expect(line, const LineTotals(subtotal: 3, itbis: 1));
    });

    test('31 de un servicio: 5,000 + 18 % = 5,900', () {
      final totals = InvoiceCalculator.totals([
        fakeLine(quantity: 100, unitPrice: 500000, kind: ItemKind.servicio),
      ]);

      expect(totals.subtotal, 500000);
      expect(totals.totalItbis, 90000);
      expect(totals.total, 590000);
    });

    test('sin líneas todo es cero', () {
      final totals = InvoiceCalculator.totals(const []);

      expect(totals.total, 0);
      expect(totals.lines, isEmpty);
    });

    test('los máximos no desbordan el entero', () {
      final totals = InvoiceCalculator.totals([
        fakeLine(
          quantity: InvoiceLimits.maxQuantity,
          unitPrice: InvoiceLimits.maxUnitPrice,
        ),
      ]);

      expect(totals.subtotal, 99999989900000);
      expect(totals.total, greaterThan(totals.subtotal));
    });
  });

  group('InvoiceValidator', () {
    const line = InvoiceLine(
      id: 1,
      descripcion: 'Servicio',
      quantity: 100,
      unitPrice: 100000,
    );

    test('31 exige RNC y razón social', () {
      final issues = InvoiceValidator.issues(
        const InvoiceDraft(type: InvoiceType.creditoFiscal, lines: [line]),
      );

      expect(issues.map((issue) => issue.message), [
        InvoiceValidator.rncRequired31,
        InvoiceValidator.businessNameRequired,
      ]);
    });

    test('31 completa no tiene problemas; el RNC admite guiones', () {
      final issues = InvoiceValidator.issues(
        const InvoiceDraft(
          type: InvoiceType.creditoFiscal,
          rnc: '1-31-88068-1',
          razonSocial: 'EMPRESA EJEMPLO SRL',
          lines: [line],
        ),
      );

      expect(issues, isEmpty);
    });

    test('RNC de 9 u 11 dígitos', () {
      for (final rnc in ['131880681', '00112345678']) {
        expect(InvoiceDraft(rnc: rnc).hasValidRnc, isTrue, reason: rnc);
      }

      for (final rnc in [
        '12345678',
        '1234567890',
        '13188068A',
        '123456789012',
      ]) {
        final issues = InvoiceValidator.issues(
          InvoiceDraft(rnc: rnc, lines: const [line]),
        );
        expect(issues, [
          const InvoiceIssue(InvoiceField.rnc, InvoiceValidator.rncFormat),
        ], reason: rnc);
      }
    });

    test('32 sin cliente es válida por debajo de RD\$250,000', () {
      final issues = InvoiceValidator.issues(
        InvoiceDraft(
          lines: [fakeLine(quantity: 100, unitPrice: 21186440)],
        ), // 211,864.40 + 18 % = 249,999.99
      );

      expect(issues, isEmpty);
    });

    test('32 desde RD\$250,000 exige el RNC', () {
      final issues = InvoiceValidator.issues(
        InvoiceDraft(lines: [fakeLine(quantity: 300, unitPrice: 10000000)]),
      );

      expect(issues.single.message, InvoiceValidator.rncRequiredLarge32);
    });

    test('sin productos no se puede emitir', () {
      final issues = InvoiceValidator.issues(const InvoiceDraft());

      expect(issues.single.message, InvoiceValidator.noLines);
    });

    test('longitudes máximas', () {
      final issues = InvoiceValidator.issues(
        InvoiceDraft(
          lines: const [line],
          razonSocial: 'X' * 151,
          direccion: 'X' * 101,
          notas: 'X' * 251,
        ),
      );

      expect(issues.map((issue) => issue.field), [
        InvoiceField.razonSocial,
        InvoiceField.direccion,
        InvoiceField.notas,
      ]);
    });

    test('campos del editor de líneas', () {
      expect(InvoiceValidator.description(''), 'Escribe la descripción.');
      expect(InvoiceValidator.description('X' * 81), 'Máximo 80 caracteres.');
      expect(InvoiceValidator.description('Pan'), isNull);

      expect(InvoiceValidator.quantity(''), 'Escribe la cantidad.');
      expect(
        InvoiceValidator.quantity('0'),
        'La cantidad debe ser mayor que 0.',
      );
      expect(InvoiceValidator.quantity('1.255'), 'Máximo 2 decimales.');
      expect(InvoiceValidator.quantity('-1'), 'Cantidad no válida.');
      expect(InvoiceValidator.quantity('100000'), contains('99,999.99'));
      expect(InvoiceValidator.quantity('2,5'), isNull);

      expect(InvoiceValidator.unitPrice(''), 'Escribe el precio.');
      expect(InvoiceValidator.unitPrice('0'), isNull);
      expect(InvoiceValidator.unitPrice('10000000'), contains('9,999,999.99'));

      expect(
        InvoiceValidator.discount('', quantity: '1', unitPrice: '10'),
        isNull,
      );
      expect(
        InvoiceValidator.discount('10', quantity: '1', unitPrice: '10'),
        isNull,
      );
      expect(
        InvoiceValidator.discount('15', quantity: '1', unitPrice: '10'),
        'El descuento supera el monto de la línea.',
      );
      expect(
        InvoiceValidator.discount('1.5', quantity: '2.5', unitPrice: '10.01'),
        isNull,
      );
    });

    test('una línea inválida se señala con su número', () {
      final issues = InvoiceValidator.issues(
        InvoiceDraft(lines: [line, fakeLine(id: 2, quantity: 0)]),
      );

      expect(issues.single.message, startsWith('Línea 2:'));
    });
  });

  group('InvoiceReconciliation', () {
    final lines = [fakeLine(), fakeLine(id: 2, itbisRate: 16)];

    test('sin diferencias si la API calcula igual', () {
      final local = InvoiceCalculator.totals(lines);
      final api = fakeCalculation(InvoiceDraft(lines: lines)).totals;

      expect(InvoiceReconciliation.compare(local, api), isEmpty);
    });

    test('señala cada monto distinto', () {
      final local = InvoiceCalculator.totals(lines);
      final api = fakeCalculation(
        InvoiceDraft(lines: lines),
        totalOffset: 1,
      ).totals;

      expect(InvoiceReconciliation.compare(local, api), [
        TotalsDifference('Total', local.total, local.total + 1),
      ]);
    });

    test('distinta cantidad de líneas', () {
      final local = InvoiceCalculator.totals(lines);
      final api = InvoiceCalculator.totals(lines.take(1).toList());

      final differences = InvoiceReconciliation.compare(local, api);

      expect(differences.first.label, 'Cantidad de líneas');
      expect(differences.first.isCount, isTrue);
    });
  });
}
