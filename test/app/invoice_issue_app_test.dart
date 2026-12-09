// FAC-003: emisión desde el formulario con la aplicación completa.
//
// API y GPS simulados (InvoiceTestDoubles y LocationTestDoubles): ninguna
// llamada real y ninguna factura emitida.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_form_screen.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_issued_screen.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';
import 'package:facturacion_electronica/shared/widgets/primary_button.dart';

import '../support/app_test_harness.dart';
import '../support/invoice_test_doubles.dart';
import '../support/location_test_doubles.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

class _App {
  final AppTestHarness app;
  final InvoiceTestDoubles invoices;
  final LocationTestDoubles location;

  _App(this.app, this.invoices, this.location);

  FakeInvoiceRepository get repository => invoices.repository;
}

/// Inicia sesión, abre «Nueva factura» y la deja lista para emitir (32 con
/// un producto y la API confirmando los totales).
Future<_App> _readyInvoice(
  WidgetTester tester, {
  void Function(FakeInvoiceRepository repository)? setup,
  List<Object>? locationResults,
}) async {
  final invoices = InvoiceTestDoubles();
  final location = LocationTestDoubles(results: locationResults);
  setup?.call(invoices.repository);

  final app = AppTestHarness(
    extraOverrides: [...invoices.overrides, ...location.overrides],
  );
  await app.pumpApp(tester);

  await tester.enterText(_field('Correo'), 'prueba@example.com');
  await tester.enterText(_field('Contraseña'), 'clave_simulada');
  await _tapText(tester, 'Entrar');
  expect(find.byType(MainShell), findsOneWidget);
  await _tapText(tester, 'Facturas');
  await _tapText(tester, 'Nueva factura');
  expect(find.byType(InvoiceFormScreen), findsOneWidget);

  await _tapText(tester, 'Agregar producto o servicio');
  await tester.enterText(_field('Descripción'), 'Refresco');
  await tester.enterText(_field('Cantidad'), '2');
  await tester.enterText(_field('Precio unitario'), '50');
  await tester.pump();
  await _tapText(tester, 'Agregar');

  await tester.pump(const Duration(milliseconds: 20));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('invoice-ready')), findsOneWidget);

  return _App(app, invoices, location);
}

PrimaryButton _issueButton(WidgetTester tester) =>
    tester.widget<PrimaryButton>(find.byKey(const Key('invoice-issue')));

void main() {
  testWidgets('«Emitir factura» está desactivado hasta que la factura esté '
      'lista', (tester) async {
    final invoices = InvoiceTestDoubles();
    final location = LocationTestDoubles();
    final app = AppTestHarness(
      extraOverrides: [...invoices.overrides, ...location.overrides],
    );
    await app.pumpApp(tester);
    await tester.enterText(_field('Correo'), 'prueba@example.com');
    await tester.enterText(_field('Contraseña'), 'clave_simulada');
    await _tapText(tester, 'Entrar');
    await _tapText(tester, 'Facturas');
    await _tapText(tester, 'Nueva factura');

    await tester.ensureVisible(find.byKey(const Key('invoice-issue')));
    expect(_issueButton(tester).onPressed, isNull);

    await app.dispose(tester);
  });

  testWidgets('Emitir: confirma, envía con la ubicación y muestra el NCF', (
    tester,
  ) async {
    final form = await _readyInvoice(tester);
    expect(_issueButton(tester).onPressed, isNotNull);

    await _tapText(tester, 'Emitir factura');
    expect(find.text('¿Emitir la factura?'), findsOneWidget);
    expect(find.text('Consumidor final'), findsOneWidget);
    expect(find.text('RD\$ 118.00'), findsWidgets);

    await _tapText(tester, 'Emitir');

    final call = form.repository.issued.single;
    expect(call.uid, 'uid-1');
    expect(call.location, fakeGeoLocation());
    expect(find.byType(InvoiceIssuedScreen), findsOneWidget);
    expect(find.byType(InvoiceFormScreen), findsNothing);
    expect(find.text('E320000000001'), findsOneWidget);
    expect(find.text('Aceptada por la DGII'), findsOneWidget);
    expect(
      (tester.widget(find.byKey(const Key('issued-total'))) as Text).data,
      'RD\$ 118.00',
    );
    expect(form.repository.statusChecks, isEmpty);

    await form.app.dispose(tester);
  });

  testWidgets('«Revisar» cancela sin emitir', (tester) async {
    final form = await _readyInvoice(tester);

    await _tapText(tester, 'Emitir factura');
    await _tapText(tester, 'Revisar');

    expect(form.repository.issued, isEmpty);
    expect(find.byType(InvoiceFormScreen), findsOneWidget);

    await form.app.dispose(tester);
  });

  testWidgets('Error de la API: se queda en el formulario y explica que '
      'reintentar no duplica', (tester) async {
    final form = await _readyInvoice(
      tester,
      setup: (repository) => repository.issueFailure = const ApiException(
        message: 'Error comunicando con DGII',
        statusCode: 502,
      ),
    );

    await _tapText(tester, 'Emitir factura');
    await _tapText(tester, 'Emitir');

    expect(find.byType(InvoiceFormScreen), findsOneWidget);
    expect(find.textContaining('Error comunicando con DGII'), findsOneWidget);
    expect(
      find.textContaining('no se creará una factura duplicada'),
      findsOneWidget,
    );

    form.repository.issueFailure = null;
    await _tapText(tester, 'Emitir factura');
    await _tapText(tester, 'Emitir');

    expect(form.repository.issued.map((c) => c.uid), ['uid-1', 'uid-1']);
    expect(find.byType(InvoiceIssuedScreen), findsOneWidget);

    await form.app.dispose(tester);
  });

  testWidgets('Sin ubicación no se emite', (tester) async {
    final form = await _readyInvoice(
      tester,
      locationResults: [fakeGeoLocation(), LocationFailure.serviceDisabled],
    );
    // La lectura del formulario ya no está vigente: se pide una nueva.
    form.location.now = fakeReadingTime.add(const Duration(minutes: 5));

    await _tapText(tester, 'Emitir factura');
    await _tapText(tester, 'Emitir');

    expect(form.repository.issued, isEmpty);
    expect(find.textContaining('falta la ubicación'), findsOneWidget);
    expect(find.byType(InvoiceFormScreen), findsOneWidget);

    await form.app.dispose(tester);
  });

  testWidgets('Factura enviada: consulta el estado hasta la respuesta final', (
    tester,
  ) async {
    final form = await _readyInvoice(
      tester,
      setup: (repository) {
        repository.onIssue = (call) =>
            fakeIssuedInvoice(uid: call.uid, estado: DgiiStatus.enviado);
        repository.statusResults = [
          fakeStatusCheck(DgiiStatus.enviado),
          fakeStatusCheck(
            DgiiStatus.aceptadoConObservaciones,
            mensajeDgii: 'Aceptado con observaciones de prueba',
          ),
        ];
      },
    );

    await _tapText(tester, 'Emitir factura');
    await tester.tap(find.text('Emitir').last);
    // Hay una barra de progreso animada: se avanza el reloj a mano.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.byType(InvoiceIssuedScreen), findsOneWidget);
    expect(form.repository.statusChecks, hasLength(2));
    expect(find.text('Aceptada con observaciones'), findsOneWidget);
    expect(find.text('Aceptado con observaciones de prueba'), findsOneWidget);
    expect(find.text('Consultando el estado en la DGII…'), findsNothing);

    await form.app.dispose(tester);
  });

  testWidgets('«Nueva factura» desde el resultado abre un formulario vacío', (
    tester,
  ) async {
    final form = await _readyInvoice(tester);
    await _tapText(tester, 'Emitir factura');
    await _tapText(tester, 'Emitir');

    await _tapText(tester, 'Nueva factura');

    expect(find.byType(InvoiceFormScreen), findsOneWidget);
    expect(find.text('Todavía no hay productos.'), findsOneWidget);

    await form.app.dispose(tester);
  });
}
