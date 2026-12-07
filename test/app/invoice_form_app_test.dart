// FAC-001: formulario de factura con la aplicación completa.
//
// API y GPS simulados (InvoiceTestDoubles y LocationTestDoubles): ninguna
// llamada real.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_validator.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_form_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';
import '../support/invoice_test_doubles.dart';
import '../support/location_test_doubles.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);
Finder _textField(String label) => find.widgetWithText(TextField, label);

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;

  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Espera la pausa del cálculo (10 ms en las pruebas) y la respuesta.
Future<void> _settleCalculation(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pumpAndSettle();
}

String _text(Key key) =>
    (find.byKey(key).evaluate().single.widget as Text).data!;

class _Form {
  final AppTestHarness app;
  final InvoiceTestDoubles invoices;
  final LocationTestDoubles location;

  _Form(this.app, this.invoices, this.location);

  FakeInvoiceRepository get repository => invoices.repository;
}

/// Inicia sesión (repositorio simulado) y abre «Nueva factura» desde la
/// pestaña Facturas.
Future<_Form> _openForm(
  WidgetTester tester, {
  void Function(FakeInvoiceRepository repository)? setup,
}) async {
  final invoices = InvoiceTestDoubles();
  final location = LocationTestDoubles();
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

  return _Form(app, invoices, location);
}

/// Agrega un producto con el editor.
Future<void> _addLine(
  WidgetTester tester, {
  String descripcion = 'Refresco',
  String cantidad = '2',
  String precio = '50',
  String? descuento,
}) async {
  await _tapText(tester, 'Agregar producto o servicio');
  expect(find.text('Agregar producto o servicio'), findsNWidgets(2));

  await tester.enterText(_field('Descripción'), descripcion);
  await tester.enterText(_field('Cantidad'), cantidad);
  await tester.enterText(_field('Precio unitario'), precio);
  if (descuento != null) {
    await tester.enterText(_field('Descuento (opcional)'), descuento);
  }
  await tester.pump();

  await _tapText(tester, 'Agregar');
}

void main() {
  testWidgets(
    'Desde Facturas abre el formulario: 32, sin productos y con GPS',
    (tester) async {
      final form = await _openForm(tester);

      expect(find.text('Nueva factura'), findsOneWidget);
      expect(find.text('Factura de Consumo'), findsOneWidget);
      expect(find.text('Todavía no hay productos.'), findsOneWidget);
      expect(_text(const Key('invoice-total')), 'RD\$ 0.00');
      expect(
        find.text('Agrega productos para comprobar los totales con la API.'),
        findsOneWidget,
      );
      expect(find.text('• ${InvoiceValidator.noLines}'), findsOneWidget);

      // Catálogos de la API y ubicación de FAC-002.
      expect(form.repository.catalogCalls, 1);
      expect(find.text('Contado'), findsOneWidget);
      expect(find.text('Efectivo'), findsOneWidget);
      expect(form.location.service.calls, 1);
      expect(find.byKey(const Key('location-ready')), findsOneWidget);

      await form.app.dispose(tester);
    },
  );

  testWidgets('Agregar un producto: totales, API y lista para emitir', (
    tester,
  ) async {
    final form = await _openForm(tester);

    await _tapText(tester, 'Agregar producto o servicio');
    await tester.enterText(_field('Descripción'), 'Refresco');
    await tester.enterText(_field('Cantidad'), '2');
    await tester.enterText(_field('Precio unitario'), '50');
    await tester.pump();

    expect(
      _text(const Key('line-preview')),
      'Subtotal RD\$ 100.00 · ITBIS RD\$ 18.00',
    );

    await _tapText(tester, 'Agregar');
    expect(find.text('Refresco'), findsOneWidget);
    expect(find.text('2 × RD\$ 50.00 · ITBIS 18 %'), findsOneWidget);
    expect(_text(const Key('invoice-subtotal')), 'RD\$ 100.00');
    expect(_text(const Key('invoice-total-itbis')), 'RD\$ 18.00');
    expect(_text(const Key('invoice-total')), 'RD\$ 118.00');

    await _settleCalculation(tester);

    expect(form.repository.calculated, hasLength(1));
    expect(find.byKey(const Key('api-check-match')), findsOneWidget);
    expect(
      find.text('Envío a la DGII: RFCE (resumen factura consumo)'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('invoice-ready')), findsOneWidget);

    await form.app.dispose(tester);
  });

  testWidgets('El editor valida los campos y no agrega líneas inválidas', (
    tester,
  ) async {
    final form = await _openForm(tester);

    await _tapText(tester, 'Agregar producto o servicio');
    await tester.enterText(_field('Cantidad'), '');
    await _tapText(tester, 'Agregar');

    expect(find.text('Escribe la descripción.'), findsOneWidget);
    expect(find.text('Escribe la cantidad.'), findsOneWidget);
    expect(find.text('Escribe el precio.'), findsOneWidget);

    await tester.enterText(_field('Descripción'), 'Agua');
    await tester.enterText(_field('Cantidad'), '0');
    await tester.enterText(_field('Precio unitario'), '10.505');
    await tester.enterText(_field('Descuento (opcional)'), '5');
    await tester.pump();

    expect(find.text('La cantidad debe ser mayor que 0.'), findsOneWidget);
    expect(find.text('Máximo 2 decimales.'), findsOneWidget);

    await tester.enterText(_field('Cantidad'), '1');
    await tester.enterText(_field('Precio unitario'), '4');
    await tester.pump();
    expect(
      find.text('El descuento supera el monto de la línea.'),
      findsOneWidget,
    );
    await _tapText(tester, 'Agregar');

    // El editor sigue abierto y no se agregó nada.
    expect(find.text('Agregar producto o servicio'), findsNWidgets(2));

    await _tapText(tester, 'Cancelar');
    expect(find.text('Todavía no hay productos.'), findsOneWidget);
    expect(form.repository.calculated, isEmpty);

    await form.app.dispose(tester);
  });

  testWidgets('Descuento, tasas distintas y servicio en el resumen', (
    tester,
  ) async {
    final form = await _openForm(tester);

    await _addLine(
      tester,
      descripcion: 'Agua',
      cantidad: '1',
      precio: '40',
      descuento: '5',
    );

    // Segunda línea: servicio exento con coma decimal.
    await _tapText(tester, 'Agregar producto o servicio');
    await tester.enterText(_field('Descripción'), 'Instalación');
    await tester.enterText(_field('Cantidad'), '2,5');
    await tester.enterText(_field('Precio unitario'), '10.01');
    await _tapText(tester, 'Servicio');
    await tester.tap(find.text('ITBIS 18% (estándar)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exento de ITBIS').last);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Agregar');

    expect(
      find.text('1 × RD\$ 40.00 · ITBIS 18 % · Descuento RD\$ 5.00'),
      findsOneWidget,
    );
    expect(find.text('2.5 × RD\$ 10.01 · Exento · Servicio'), findsOneWidget);
    // 35.00 + 6.30 de ITBIS; 25.03 exento.
    expect(_text(const Key('invoice-subtotal')), 'RD\$ 60.03');
    expect(_text(const Key('invoice-total')), 'RD\$ 66.33');

    await _settleCalculation(tester);
    // Un cálculo por cada producto agregado.
    expect(form.repository.calculated, hasLength(2));
    final sent = form.repository.calculated.last;
    expect(sent.lines, hasLength(2));
    expect(sent.lines.last.itbisRate, 0);
    expect(sent.lines.last.quantity, 250);

    await form.app.dispose(tester);
  });

  testWidgets('Factura 31: exige RNC y razón social del cliente', (
    tester,
  ) async {
    final form = await _openForm(tester);
    await _addLine(tester);
    await _settleCalculation(tester);

    await _tapText(tester, '31 · Crédito fiscal');
    expect(find.text('Factura de Crédito Fiscal'), findsOneWidget);
    expect(find.text('• ${InvoiceValidator.rncRequired31}'), findsOneWidget);
    expect(
      find.text('• ${InvoiceValidator.businessNameRequired}'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('invoice-ready')), findsNothing);

    await tester.enterText(_textField('RNC o cédula'), '1234');
    await tester.pump();
    expect(find.text(InvoiceValidator.rncFormat), findsWidgets);

    await tester.enterText(_textField('RNC o cédula'), '131880681');
    await tester.enterText(_textField('Razón social'), 'EMPRESA EJEMPLO SRL');
    await _settleCalculation(tester);

    expect(find.text(InvoiceValidator.rncFormat), findsNothing);
    expect(find.byKey(const Key('invoice-ready')), findsOneWidget);
    expect(form.repository.calculated.last.normalizedRnc, '131880681');

    await form.app.dispose(tester);
  });

  testWidgets('Diferencias con la API: se muestran y manda la API', (
    tester,
  ) async {
    final form = await _openForm(
      tester,
      setup: (repository) =>
          repository.onCalculate = (draft) =>
              fakeCalculation(draft, totalOffset: 1),
    );

    await _addLine(tester);
    await _settleCalculation(tester);

    expect(find.byKey(const Key('api-check-mismatch')), findsOneWidget);
    expect(
      find.text('Total: teléfono RD\$ 118.00 · API RD\$ 118.01'),
      findsOneWidget,
    );

    await form.app.dispose(tester);
  });

  testWidgets('Avisos de la API y factura no válida para emitir', (
    tester,
  ) async {
    final form = await _openForm(
      tester,
      setup: (repository) => repository.onCalculate = (draft) =>
          fakeCalculation(
            draft,
            avisos: ['Factura 32 de RD\$250,000 o más requiere rnc_receptor.'],
          ),
    );

    await _addLine(tester);
    await _settleCalculation(tester);

    expect(
      find.text('Factura 32 de RD\$250,000 o más requiere rnc_receptor.'),
      findsOneWidget,
    );
    expect(
      find.text(
        '• La API indica que la factura todavía no es válida para emitir.',
      ),
      findsOneWidget,
    );

    await form.app.dispose(tester);
  });

  testWidgets('Error de la API: mensaje y «Reintentar»', (tester) async {
    final form = await _openForm(
      tester,
      setup: (repository) => repository.calculateFailure = const ApiException(
        message: 'Demasiadas solicitudes. Intenta más tarde.',
        statusCode: 429,
        retryAfter: 30,
      ),
    );

    await _addLine(tester);
    await _settleCalculation(tester);

    expect(
      find.text('Demasiadas solicitudes. Intenta más tarde.'),
      findsOneWidget,
    );
    expect(
      find.text('Falta comprobar los totales con la API.'),
      findsOneWidget,
    );

    form.repository.calculateFailure = null;
    await _tapText(tester, 'Reintentar');

    expect(form.repository.calculated, hasLength(2));
    expect(find.byKey(const Key('api-check-match')), findsOneWidget);

    await form.app.dispose(tester);
  });

  testWidgets('Editar y eliminar un producto', (tester) async {
    final form = await _openForm(tester);
    await _addLine(tester);
    await _settleCalculation(tester);

    await _tapText(tester, 'Refresco');
    expect(find.text('Editar producto o servicio'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(_field('Cantidad')).controller!.text,
      '2',
    );

    await tester.enterText(_field('Cantidad'), '3');
    await _tapText(tester, 'Guardar');

    expect(find.text('3 × RD\$ 50.00 · ITBIS 18 %'), findsOneWidget);
    expect(_text(const Key('invoice-total')), 'RD\$ 177.00');

    await tester.ensureVisible(find.byTooltip('Eliminar'));
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();

    expect(find.text('Todavía no hay productos.'), findsOneWidget);
    expect(_text(const Key('invoice-total')), 'RD\$ 0.00');

    await form.app.dispose(tester);
  });

  testWidgets('Catálogos no disponibles: error y reintento', (tester) async {
    final form = await _openForm(
      tester,
      setup: (repository) => repository.catalogsFailure = const ApiException(
        message: 'No se pudo establecer conexión.',
      ),
    );

    expect(find.text('No se pudo establecer conexión.'), findsOneWidget);
    expect(find.text('Agregar producto o servicio'), findsNothing);
    // Sin formulario no se pide la ubicación.
    expect(form.location.service.calls, 0);

    form.repository.catalogsFailure = null;
    await _tapText(tester, 'Reintentar');

    expect(find.text('Agregar producto o servicio'), findsOneWidget);
    expect(form.repository.catalogCalls, 2);

    await form.app.dispose(tester);
  });

  testWidgets('Al salir se descarta la factura; los catálogos se conservan', (
    tester,
  ) async {
    final form = await _openForm(tester);
    await _addLine(tester);
    await _settleCalculation(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InvoiceFormScreen), findsNothing);

    await _tapText(tester, 'Nueva factura');
    expect(find.text('Todavía no hay productos.'), findsOneWidget);
    expect(form.repository.catalogCalls, 1);
    expect(form.location.service.calls, 2);

    await form.app.dispose(tester);
  });
}
