// FAC-001: controlador del formulario y comprobación con la API simulada.
//
// Usa el reloj simulado de `testWidgets`: `tester.pump(d)` avanza el tiempo
// y ejecuta las microtareas, sin esperas reales.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_form_controller.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_providers.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_validator.dart';

import '../../../support/invoice_test_doubles.dart';

const _delay = Duration(milliseconds: 800);

void main() {
  late FakeInvoiceRepository repository;
  late ProviderContainer container;
  var disposed = false;

  void dispose() {
    if (disposed) return;
    disposed = true;
    container.dispose();
  }

  /// Crea el contenedor y lo libera al terminar, para que no queden
  /// temporizadores pendientes.
  void controllerTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      disposed = false;
      repository = FakeInvoiceRepository();
      container = ProviderContainer(
        overrides: [
          invoiceRepositoryProvider.overrideWithValue(repository),
          invoiceCalculationDelayProvider.overrideWithValue(_delay),
        ],
      );
      // Mantiene vivo el controlador autoDispose durante la prueba.
      container.listen(invoiceFormControllerProvider, (_, _) {});

      await body(tester);
      dispose();
    });
  }

  InvoiceFormState state() => container.read(invoiceFormControllerProvider);
  InvoiceFormController controller() =>
      container.read(invoiceFormControllerProvider.notifier);

  /// Espera la pausa del cálculo y la respuesta simulada.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(_delay);
    await tester.pump();
  }

  controllerTest('empieza como factura 32 vacía, sin consultar la API', (
    tester,
  ) async {
    expect(state().draft.type, InvoiceType.consumo);
    expect(state().totals.total, 0);
    expect(state().check.status, ApiCheckStatus.idle);
    expect(state().issues.single.message, InvoiceValidator.noLines);

    await tester.pump(const Duration(seconds: 5));
    expect(repository.calculated, isEmpty);
  });

  controllerTest('al agregar un producto calcula en el teléfono y en la API', (
    tester,
  ) async {
    controller().addLine(fakeLine());

    // 2 × 50.00 + 18 %
    expect(state().totals.total, 11800);
    expect(state().check.status, ApiCheckStatus.waiting);
    expect(repository.calculated, isEmpty);

    await settle(tester);

    expect(repository.calculated, hasLength(1));
    expect(state().check.status, ApiCheckStatus.ready);
    expect(state().differences, isEmpty);
    expect(state().issues, isEmpty);
    expect(state().readyToIssue, isTrue);
  });

  controllerTest('los cambios seguidos generan una sola solicitud', (
    tester,
  ) async {
    controller().addLine(fakeLine());
    await tester.pump(const Duration(milliseconds: 300));
    controller().addLine(fakeLine(descripcion: 'Pan', itbisRate: 0));
    await tester.pump(const Duration(milliseconds: 300));
    controller().setType(InvoiceType.creditoFiscal);

    await settle(tester);

    expect(repository.calculated, hasLength(1));
    expect(repository.calculated.single.lines, hasLength(2));
    expect(repository.calculated.single.type, InvoiceType.creditoFiscal);
  });

  controllerTest('razón social, pago y notas no repiten el cálculo', (
    tester,
  ) async {
    controller().addLine(fakeLine());
    await settle(tester);

    controller()
      ..setRazonSocial('EMPRESA')
      ..setDireccion('Calle 1')
      ..setTipoPago(2)
      ..setFormaPago(3)
      ..setNotas('Nota')
      // Un RNC incompleto no se envía, así que tampoco cambia el cálculo.
      ..setRnc('13188');
    await tester.pump(_delay * 2);

    expect(repository.calculated, hasLength(1));
    expect(state().check.status, ApiCheckStatus.ready);
    expect(state().draft.tipoPago, 2);
    expect(state().draft.formaPago, 3);

    // Con el RNC completo sí cambia.
    controller().setRnc('131880681');
    await settle(tester);
    expect(repository.calculated, hasLength(2));
  });

  controllerTest('editar y eliminar líneas', (tester) async {
    controller()
      ..addLine(fakeLine(descripcion: 'A'))
      ..addLine(fakeLine(descripcion: 'B'));

    final first = state().draft.lines.first;
    expect(state().draft.lines.map((line) => line.id), [1, 2]);

    controller().updateLine(
      fakeLine(id: first.id, descripcion: 'A2', quantity: 100),
    );
    expect(state().draft.lines.first.descripcion, 'A2');
    expect(state().totals.lines.first.subtotal, 5000);

    controller().removeLine(first.id);
    expect(state().draft.lines.single.descripcion, 'B');

    controller().removeLine(state().draft.lines.single.id);
    expect(state().check.status, ApiCheckStatus.idle);

    await settle(tester);
    expect(repository.calculated, isEmpty);
  });

  controllerTest('una respuesta de un estado anterior se descarta', (
    tester,
  ) async {
    final gate = Completer<void>();
    repository.calculateGate = gate;

    controller().addLine(fakeLine());
    await tester.pump(_delay);
    expect(state().check.status, ApiCheckStatus.loading);

    // Cambio mientras la API responde.
    controller().addLine(fakeLine(descripcion: 'Pan'));
    await tester.pump(_delay);
    expect(repository.calculated, hasLength(1));

    repository.calculateGate = null;
    gate.complete();
    await tester.pump();

    // La primera respuesta no se muestra; se pidió la del estado nuevo.
    expect(repository.calculated, hasLength(2));
    expect(repository.calculated.last.lines, hasLength(2));
    expect(state().check.status, ApiCheckStatus.ready);
    expect(state().differences, isEmpty);
  });

  controllerTest('diferencias con la API', (tester) async {
    repository.onCalculate = (draft) => fakeCalculation(draft, totalOffset: 1);

    controller().addLine(fakeLine());
    await settle(tester);

    expect(state().differences.single.label, 'Total');
    expect(state().differences.single.api, 11801);
  });

  controllerTest('la API indica que no es válida para emitir', (tester) async {
    repository.onCalculate = (draft) => fakeCalculation(
      draft,
      avisos: ['e-CF 31 requiere rnc_receptor y razon_social_receptor.'],
    );

    controller().addLine(fakeLine());
    await settle(tester);

    expect(state().check.calculation!.validaParaEmitir, isFalse);
    expect(state().readyToIssue, isFalse);
  });

  controllerTest('error: sin reintento automático; «Reintentar» repite', (
    tester,
  ) async {
    repository.calculateFailure = const ApiException(
      message: 'Demasiadas solicitudes. Intenta más tarde.',
      statusCode: 429,
      retryAfter: 30,
    );

    controller().addLine(fakeLine());
    await settle(tester);

    expect(state().check.status, ApiCheckStatus.failure);
    expect(state().check.failure!.statusCode, 429);

    await tester.pump(const Duration(minutes: 2));
    expect(repository.calculated, hasLength(1));

    repository.calculateFailure = null;
    controller().recalculate();
    await tester.pump();

    expect(repository.calculated, hasLength(2));
    expect(state().check.status, ApiCheckStatus.ready);
  });

  controllerTest('un error inesperado se muestra como fallo del cálculo', (
    tester,
  ) async {
    repository.onCalculate = (_) => throw StateError('inesperado');

    controller().addLine(fakeLine());
    await settle(tester);

    expect(state().check.status, ApiCheckStatus.failure);
    expect(state().check.failure!.code, 'UNKNOWN');
  });

  controllerTest('31 sin cliente: problemas locales aunque la API calcule', (
    tester,
  ) async {
    controller()
      ..setType(InvoiceType.creditoFiscal)
      ..addLine(fakeLine());
    await settle(tester);

    expect(state().issues.map((issue) => issue.message), [
      InvoiceValidator.rncRequired31,
      InvoiceValidator.businessNameRequired,
    ]);
    expect(state().readyToIssue, isFalse);

    controller()
      ..setRnc('131880681')
      ..setRazonSocial('EMPRESA EJEMPLO SRL');
    await settle(tester);

    expect(state().issues, isEmpty);
    expect(state().readyToIssue, isTrue);
  });

  controllerTest('al liberarse cancela el cálculo pendiente', (tester) async {
    controller().addLine(fakeLine());
    dispose();

    await tester.pump(_delay * 2);
    expect(repository.calculated, isEmpty);
  });

  group('catálogos', () {
    controllerTest('se cargan una vez y se comparten', (tester) async {
      container.listen(invoiceCatalogsProvider, (_, _) {});
      await tester.pump();

      expect(container.read(invoiceCatalogsProvider).catalogs, isNotNull);

      await container.read(invoiceCatalogsProvider.notifier).load();
      expect(repository.catalogCalls, 1);
    });

    controllerTest('error y reintento manual', (tester) async {
      repository.catalogsFailure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );

      container.listen(invoiceCatalogsProvider, (_, _) {});
      await tester.pump();

      final failed = container.read(invoiceCatalogsProvider);
      expect(failed.catalogs, isNull);
      expect(failed.failure!.message, 'No se pudo establecer conexión.');

      await tester.pump(const Duration(minutes: 1));
      expect(repository.catalogCalls, 1);

      repository.catalogsFailure = null;
      container.read(invoiceCatalogsProvider.notifier).load();
      await tester.pump();

      expect(container.read(invoiceCatalogsProvider).catalogs, isNotNull);
      expect(repository.catalogCalls, 2);
    });
  });
}
