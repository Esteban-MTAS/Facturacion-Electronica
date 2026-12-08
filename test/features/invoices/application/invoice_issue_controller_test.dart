// FAC-003: emisión y consulta del estado DGII con la API y el GPS
// simulados. Usa el reloj de `testWidgets`: `tester.pump(d)` avanza el
// tiempo sin esperas reales.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_form_controller.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_issue_controller.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_status_controller.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';
import 'package:facturacion_electronica/features/location/application/location_controller.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';

import '../../../support/invoice_test_doubles.dart';
import '../../../support/location_test_doubles.dart';

void main() {
  late InvoiceTestDoubles invoices;
  late LocationTestDoubles location;
  late ProviderContainer container;

  FakeInvoiceRepository repository() => invoices.repository;

  void containerTest(
    String description,
    Future<void> Function(WidgetTester tester) body, {
    List<Object>? locationResults,
  }) {
    testWidgets(description, (tester) async {
      invoices = InvoiceTestDoubles();
      location = LocationTestDoubles(results: locationResults);
      container = ProviderContainer(
        overrides: [...invoices.overrides, ...location.overrides],
      );
      // Mantiene vivos los controladores autoDispose, como la pantalla.
      container.listen(invoiceFormControllerProvider, (_, _) {});
      container.listen(invoiceIssueControllerProvider, (_, _) {});
      container.listen(locationControllerProvider, (_, _) {});

      await body(tester);
      container.dispose();
    });
  }

  InvoiceFormController form() =>
      container.read(invoiceFormControllerProvider.notifier);
  InvoiceIssueController issuer() =>
      container.read(invoiceIssueControllerProvider.notifier);
  InvoiceIssueState issueState() =>
      container.read(invoiceIssueControllerProvider);

  /// Deja el formulario listo para emitir (32 con un producto).
  Future<void> readyForm(WidgetTester tester) async {
    form().addLine(fakeLine());
    await tester.pump(invoices.delay);
    await tester.pump();
    expect(container.read(invoiceFormControllerProvider).readyToIssue, isTrue);
  }

  group('emisión', () {
    containerTest('no envía nada si el formulario no está listo', (
      tester,
    ) async {
      expect(await issuer().issue(), isNull);

      expect(repository().issued, isEmpty);
      expect(location.service.calls, 0);
      expect(issueState().phase, IssuePhase.idle);
    });

    containerTest('obtiene la ubicación y emite con el uid', (tester) async {
      await readyForm(tester);

      final invoice = await issuer().issue();

      expect(invoice, isNotNull);
      expect(location.service.calls, 1);
      final call = repository().issued.single;
      expect(call.uid, 'uid-1');
      expect(call.location, fakeGeoLocation());
      expect(call.draft.lines, hasLength(1));
      expect(issueState().phase, IssuePhase.issued);
      expect(issueState().invoice, invoice);
    });

    containerTest('sin ubicación no llama a la API', (tester) async {
      await readyForm(tester);

      expect(await issuer().issue(), isNull);

      expect(repository().issued, isEmpty);
      expect(issueState().phase, IssuePhase.failure);
      expect(issueState().locationMissing, isTrue);
    }, locationResults: [LocationFailure.permissionDenied]);

    containerTest('un error conserva el uid para reintentar sin duplicar', (
      tester,
    ) async {
      await readyForm(tester);
      repository().issueFailure = const ApiException(
        message: 'Error comunicando con DGII',
        statusCode: 502,
      );

      expect(await issuer().issue(), isNull);
      expect(issueState().phase, IssuePhase.failure);
      expect(issueState().failure?.statusCode, 502);

      repository().issueFailure = null;
      expect(await issuer().issue(), isNotNull);

      expect(repository().issued.map((c) => c.uid), ['uid-1', 'uid-1']);
    });

    containerTest('si la factura cambia tras un error, cambia el uid', (
      tester,
    ) async {
      await readyForm(tester);
      repository().issueFailure = const ApiException(message: 'Sin conexión');
      await issuer().issue();

      form().addLine(fakeLine(descripcion: 'Pan', quantity: 100));
      await tester.pump(invoices.delay);
      await tester.pump();
      repository().issueFailure = null;
      await issuer().issue();

      expect(repository().issued.map((c) => c.uid), ['uid-1', 'uid-2']);
    });

    containerTest('no envía dos veces mientras emite ni tras emitir', (
      tester,
    ) async {
      await readyForm(tester);
      repository().issueGate = Completer<void>();

      final first = issuer().issue();
      await tester.pump();
      expect(issueState().phase, IssuePhase.sending);
      expect(await issuer().issue(), isNull);

      repository().issueGate!.complete();
      final invoice = await first;
      expect(await issuer().issue(), invoice);

      expect(repository().issued, hasLength(1));
    });

    containerTest('429: muestra el error y no reintenta solo', (tester) async {
      await readyForm(tester);
      repository().issueFailure = const ApiException(
        message: 'Demasiadas solicitudes. Espere 42 s.',
        statusCode: 429,
        retryAfter: 42,
      );

      await issuer().issue();
      await tester.pump(const Duration(minutes: 2));

      expect(repository().issued, hasLength(1));
      expect(issueState().failure?.isRateLimited, isTrue);
    });
  });

  group('estado DGII', () {
    InvoiceStatusState status(IssuedInvoice invoice) =>
        container.read(invoiceStatusControllerProvider(invoice));

    void listen(IssuedInvoice invoice) =>
        container.listen(invoiceStatusControllerProvider(invoice), (_, _) {});

    containerTest('una factura con estado final no consulta', (tester) async {
      final invoice = fakeIssuedInvoice(estado: DgiiStatus.aceptado);
      listen(invoice);

      await tester.pump(const Duration(seconds: 1));

      expect(status(invoice).polling, isFalse);
      expect(repository().statusChecks, isEmpty);
    });

    containerTest('enviada: consulta cada intervalo hasta el estado final', (
      tester,
    ) async {
      repository().statusResults = [
        fakeStatusCheck(DgiiStatus.enviado),
        fakeStatusCheck(DgiiStatus.enviado),
        fakeStatusCheck(DgiiStatus.aceptado, mensajeDgii: 'Aceptado'),
      ];
      final invoice = fakeIssuedInvoice(
        tipoEcf: '31',
        estado: DgiiStatus.enviado,
      );
      listen(invoice);
      expect(status(invoice).polling, isTrue);

      for (var i = 0; i < 5; i++) {
        await tester.pump(invoices.statusInterval);
      }

      expect(repository().statusChecks, ['fac-1', 'fac-1', 'fac-1']);
      expect(status(invoice).polling, isFalse);
      expect(status(invoice).invoice.estado, DgiiStatus.aceptado);
      expect(status(invoice).invoice.mensajeDgii, 'Aceptado');
    });

    containerTest('rechazada: muestra el mensaje y deja de consultar', (
      tester,
    ) async {
      repository().statusResults = [
        fakeStatusCheck(
          DgiiStatus.rechazado,
          mensajeDgii: 'RNC del receptor no válido',
          sugerencia: 'Revise el RNC',
        ),
      ];
      final invoice = fakeIssuedInvoice(estado: DgiiStatus.enviado);
      listen(invoice);

      await tester.pump(invoices.statusInterval);
      await tester.pump(invoices.statusInterval);

      final state = status(invoice);
      expect(state.invoice.estado, DgiiStatus.rechazado);
      expect(state.invoice.mensajeDgii, 'RNC del receptor no válido');
      expect(state.sugerencia, 'Revise el RNC');
      expect(repository().statusChecks, hasLength(1));
    });

    containerTest(
      'un error detiene las consultas; «Consultar de nuevo» sigue',
      (tester) async {
        repository().statusResults = [
          const ApiException(message: 'Sin conexión'),
          fakeStatusCheck(DgiiStatus.aceptado),
        ];
        final invoice = fakeIssuedInvoice(estado: DgiiStatus.enviado);
        listen(invoice);

        await tester.pump(invoices.statusInterval);
        await tester.pump(const Duration(seconds: 1));

        expect(repository().statusChecks, hasLength(1));
        expect(status(invoice).polling, isFalse);
        expect(status(invoice).failure?.message, 'Sin conexión');

        await container
            .read(invoiceStatusControllerProvider(invoice).notifier)
            .checkNow();

        expect(repository().statusChecks, hasLength(2));
        expect(status(invoice).invoice.estado, DgiiStatus.aceptado);
        expect(status(invoice).failure, isNull);
      },
    );

    containerTest('se detiene tras el máximo de consultas', (tester) async {
      repository().statusResults = [fakeStatusCheck(DgiiStatus.enviado)];
      final invoice = fakeIssuedInvoice(estado: DgiiStatus.enviado);
      listen(invoice);

      for (var i = 0; i < InvoiceStatusState.maxChecks + 5; i++) {
        await tester.pump(invoices.statusInterval);
      }

      expect(
        repository().statusChecks,
        hasLength(InvoiceStatusState.maxChecks),
      );
      expect(status(invoice).polling, isFalse);
      expect(status(invoice).stoppedWithoutAnswer, isTrue);
    });

    containerTest('al salir de la pantalla deja de consultar', (tester) async {
      repository().statusResults = [fakeStatusCheck(DgiiStatus.enviado)];
      final invoice = fakeIssuedInvoice(estado: DgiiStatus.enviado);
      final subscription = container.listen(
        invoiceStatusControllerProvider(invoice),
        (_, _) {},
      );

      await tester.pump(invoices.statusInterval);
      subscription.close();
      await tester.pump();
      final checks = repository().statusChecks.length;

      await tester.pump(const Duration(seconds: 1));

      expect(repository().statusChecks.length, checks);
    });
  });
}
