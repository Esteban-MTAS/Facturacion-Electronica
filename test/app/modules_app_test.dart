// Flujos de los módulos nuevos dentro de la aplicación completa: dashboard,
// productos, «Mis facturas» (detalle y compartir), noticias y foro. Todo con
// dobles en memoria (ver test/support/module_test_doubles.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/shared/media/device_services.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';

import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';

import '../support/auth_test_doubles.dart';
import '../support/module_test_doubles.dart';

class _RecordingUrlOpener implements UrlOpener {
  final List<String> opened = [];

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return true;
  }
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text).last);

Future<AppTestHarness> _start(
  WidgetTester tester, {
  _RecordingUrlOpener? opener,
}) async {
  final app = AppTestHarness(
    extraOverrides: [
      if (opener != null) urlOpenerProvider.overrideWithValue(opener),
    ],
  );
  await app.saveStoredSession(fakeSession());
  await app.pumpApp(tester);
  expect(find.byType(MainShell), findsOneWidget);
  return app;
}

void main() {
  testWidgets('El dashboard carga las estadísticas al entrar', (tester) async {
    final app = await _start(tester);

    expect(find.byKey(const Key('dashboard-summary')), findsOneWidget);
    expect(find.byKey(const Key('dashboard-chart')), findsOneWidget);
    expect(app.modules.dashboard.calls, 1);

    await app.dispose(tester);
  });

  testWidgets('Productos: lista el catálogo y crea un producto', (
    tester,
  ) async {
    final app = await _start(tester);

    await _tapText(tester, 'Productos');
    expect(find.text('Café molido 1 lb'), findsOneWidget);
    expect(find.text('Consultoría por hora'), findsOneWidget);

    await _tapText(tester, 'Nuevo producto');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Pan integral',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio sin ITBIS'),
      '85.50',
    );
    await _tapText(tester, 'Crear producto');

    expect(app.modules.products.created.single.nombre, 'Pan integral');
    expect(app.modules.products.created.single.precio, 8550);
    expect(find.text('Pan integral'), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('Mis facturas: abre el detalle y comparte por WhatsApp', (
    tester,
  ) async {
    final opener = _RecordingUrlOpener();
    final app = await _start(tester, opener: opener);

    await _tapText(tester, 'Facturas');
    expect(find.byKey(const Key('invoice-record-f1')), findsOneWidget);
    expect(find.byKey(const Key('invoice-record-f2')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('invoice-record-f1')));
    expect(find.byKey(const Key('detail-status')), findsOneWidget);
    expect(find.byKey(const Key('detail-pdf')), findsOneWidget);
    expect(app.modules.history.detailCalls, contains('f1'));

    await _tap(tester, find.byKey(const Key('detail-whatsapp')));
    expect(app.modules.history.shareCalls.single, ('f1', 72));
    expect(opener.opened.single, 'https://wa.me/?text=abc');

    await app.dispose(tester);
  });

  testWidgets('Detalle: no repite «Aceptado», pero sí el motivo de rechazo', (
    tester,
  ) async {
    final app = AppTestHarness();
    app.modules.history.invoices = [
      sampleRecord().copyWith(mensajeDgii: 'Aceptado'),
      sampleRecord(
        id: 'f9',
        ncf: 'E320000000009',
        estado: DgiiStatus.rechazado,
      ).copyWith(mensajeDgii: 'Rechazado: RNC del comprador inválido'),
    ];
    await app.saveStoredSession(fakeSession());
    await app.pumpApp(tester);

    await _tapText(tester, 'Facturas');
    await _tap(tester, find.byKey(const Key('invoice-record-f1')));
    expect(find.text('Aceptado'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('invoice-record-f9')));
    expect(find.text('Rechazado: RNC del comprador inválido'), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('Noticias: lista y detalle desde el perfil', (tester) async {
    final app = await _start(tester);

    await _tapText(tester, 'Perfil');
    await _tapText(tester, 'Noticias');
    expect(
      find.text('La DGII amplía el plazo de facturación electrónica'),
      findsOneWidget,
    );

    await _tapText(tester, 'Qué es un e-CF');
    expect(find.text('Contenido completo de la noticia 2.'), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('Foro: abre una pregunta y responde', (tester) async {
    final app = await _start(tester);

    await _tapText(tester, 'Perfil');
    await _tapText(tester, 'Foro de la comunidad');
    expect(find.text('¿Cómo anulo una factura?'), findsOneWidget);

    await _tapText(tester, '¿Cómo anulo una factura?');
    expect(find.text('Con una nota de crédito.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Escribe una respuesta'),
      'Gracias, funcionó.',
    );
    await _tap(tester, find.byTooltip('Responder'));

    expect(app.modules.forum.answered.single, ('q1', 'Gracias, funcionó.'));

    await app.dispose(tester);
  });
}
