// EXT-001 dentro de la app completa: «Mi empresa» y «Tasas de cambio» desde
// el perfil. Todo con dobles en memoria (test/support/module_test_doubles.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';
import '../support/auth_test_doubles.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text).last);

Future<AppTestHarness> _start(WidgetTester tester) async {
  final app = AppTestHarness();
  await app.saveStoredSession(fakeSession());
  await app.pumpApp(tester);
  expect(find.byType(MainShell), findsOneWidget);
  await _tapText(tester, 'Perfil');
  return app;
}

void main() {
  testWidgets('Mi empresa: guarda los datos que salen en los PDF', (
    tester,
  ) async {
    final app = await _start(tester);

    await _tapText(tester, 'Mi empresa');
    expect(find.byKey(const Key('company-not-configured')), findsOneWidget);
    expect(find.textContaining('130000000'), findsOneWidget);

    final razonSocial = find.widgetWithText(TextFormField, 'Razón social');
    await tester.enterText(razonSocial, 'D');
    await _tap(tester, find.byKey(const Key('company-save')));
    expect(find.textContaining('mínimo 2 letras'), findsOneWidget);
    expect(app.modules.company.updates, isEmpty);

    await tester.enterText(razonSocial, 'Duo 404 SRL');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sitio web (opcional)'),
      'duo404',
    );
    await _tap(tester, find.byKey(const Key('company-save')));
    expect(find.textContaining('https://'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Sitio web (opcional)'),
      'https://duo404.test',
    );
    await _tap(tester, find.byKey(const Key('company-save')));

    final saved = app.modules.company.updates.single;
    expect(saved.nombre, 'Duo 404 SRL');
    expect(saved.correo, 'ana@correo.test');
    expect(saved.sitioWeb, 'https://duo404.test');
    expect(find.text('Datos de la empresa guardados.'), findsOneWidget);
    expect(find.text('Mi empresa'), findsOneWidget); // De vuelta en el perfil.

    await app.dispose(tester);
  });

  testWidgets('Tasas: lista las monedas y convierte con la API', (
    tester,
  ) async {
    final app = await _start(tester);

    await _tapText(tester, 'Tasas de cambio');
    expect(find.byKey(const Key('rate-USD')), findsOneWidget);
    expect(find.text('RD\$ 61.32'), findsOneWidget);
    expect(find.text('RD\$ 0.3921'), findsOneWidget);
    expect(app.modules.rates.fetches, 1);

    await tester.enterText(find.byKey(const Key('rates-amount')), '100');
    await _tap(tester, find.byKey(const Key('rates-convert')));

    expect(app.modules.rates.conversions.single, (10000, 'USD', 'DOP'));
    expect(find.text('6,131.58 DOP'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('rates-swap')));
    await _tap(tester, find.byKey(const Key('rates-convert')));
    expect(app.modules.rates.conversions.last, (10000, 'DOP', 'USD'));

    await app.dispose(tester);
  });
}
