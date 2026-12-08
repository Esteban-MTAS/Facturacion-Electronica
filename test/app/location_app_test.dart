// FAC-002: pruebas de widget de la ubicación con la aplicación completa,
// dentro del formulario de factura (FAC-001).
//
// GPS simulado (FakeLocationService) y API simulada (InvoiceTestDoubles):
// ninguna lectura ni llamada real. La lectura real se prueba en el emulador
// o el teléfono (docs/LOCATION_MODULE.md).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/location/domain/location_failure.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_form_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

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

/// Inicia sesión (repositorio simulado) y abre «Nueva factura» desde la
/// pestaña Facturas: el formulario pide la ubicación al abrirse.
Future<(AppTestHarness, LocationTestDoubles)> _openCheck(
  WidgetTester tester, {
  List<Object>? results,
  void Function(LocationTestDoubles location)? setup,
}) async {
  final location = LocationTestDoubles(results: results);
  setup?.call(location);

  final app = AppTestHarness(
    extraOverrides: [...InvoiceTestDoubles().overrides, ...location.overrides],
  );
  await app.pumpApp(tester);

  await tester.enterText(_field('Correo'), 'prueba@example.com');
  await tester.enterText(_field('Contraseña'), 'clave_simulada');
  await _tapText(tester, 'Entrar');
  expect(find.byType(MainShell), findsOneWidget);

  await _tapText(tester, 'Facturas');
  await _tapText(tester, 'Nueva factura');
  expect(find.byType(InvoiceFormScreen), findsOneWidget);

  return (app, location);
}

void main() {
  testWidgets('El formulario de factura pide la ubicación y la muestra', (
    tester,
  ) async {
    final (app, location) = await _openCheck(tester);

    expect(location.service.calls, 1);
    expect(find.byKey(const Key('location-ready')), findsOneWidget);
    expect(
      find.text('Latitud 18.486100 · Longitud -69.931200'),
      findsOneWidget,
    );
    expect(find.textContaining('Precisión: ±12 m'), findsOneWidget);
    expect(find.textContaining('10:30'), findsOneWidget);
    expect(find.textContaining('ubicación aproximada'), findsNothing);

    await app.dispose(tester);
  });

  testWidgets('Carga visible mientras el GPS responde', (tester) async {
    final gate = Completer<void>();

    final (app, location) = await _openCheckPending(tester, gate);

    expect(find.text('Obteniendo la ubicación…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('location-ready')), findsOneWidget);
    expect(location.service.calls, 1);

    await app.dispose(tester);
  });

  testWidgets('Ubicación aproximada: muestra el aviso', (tester) async {
    final (app, _) = await _openCheck(
      tester,
      results: [fakeGeoLocation(aproximada: true)],
    );

    expect(find.textContaining('ubicación aproximada'), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('Permiso rechazado: mensaje y reintento', (tester) async {
    final (app, location) = await _openCheck(
      tester,
      results: [LocationFailure.permissionDenied, fakeGeoLocation()],
    );

    expect(find.text(LocationFailure.permissionDenied.message), findsOneWidget);
    expect(find.text('Abrir ajustes'), findsNothing);

    await _tapText(tester, 'Reintentar');

    expect(location.service.calls, 2);
    expect(find.byKey(const Key('location-ready')), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('Permiso bloqueado: abre los ajustes y repite al volver', (
    tester,
  ) async {
    final (app, location) = await _openCheck(
      tester,
      results: [LocationFailure.permissionDeniedForever, fakeGeoLocation()],
    );

    expect(
      find.text(LocationFailure.permissionDeniedForever.message),
      findsOneWidget,
    );

    await _tapText(tester, 'Abrir ajustes');
    expect(location.service.appSettingsCalls, 1);

    // El usuario concede el permiso y vuelve a la app.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(location.service.calls, 2);
    expect(find.byKey(const Key('location-ready')), findsOneWidget);

    await app.dispose(tester);
  });

  testWidgets('GPS desactivado: «Activar ubicación» abre sus ajustes', (
    tester,
  ) async {
    final (app, location) = await _openCheck(
      tester,
      results: [LocationFailure.serviceDisabled],
    );

    expect(find.text(LocationFailure.serviceDisabled.message), findsOneWidget);

    await _tapText(tester, 'Activar ubicación');
    expect(location.service.locationSettingsCalls, 1);
    expect(location.service.appSettingsCalls, 0);

    await app.dispose(tester);
  });

  testWidgets('Ubicación simulada: se rechaza con un mensaje claro', (
    tester,
  ) async {
    final (app, _) = await _openCheck(
      tester,
      results: [LocationFailure.mocked],
    );

    expect(find.text(LocationFailure.mocked.message), findsOneWidget);
    expect(find.byKey(const Key('location-ready')), findsNothing);

    await app.dispose(tester);
  });

  testWidgets('Actualizar pide una lectura nueva', (tester) async {
    final (app, location) = await _openCheck(tester);

    await _tapText(tester, 'Actualizar');

    expect(location.service.calls, 2);

    await app.dispose(tester);
  });

  testWidgets('Al salir y volver, la pantalla pide una lectura nueva', (
    tester,
  ) async {
    final (app, location) = await _openCheck(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InvoiceFormScreen), findsNothing);

    // El estado se libera al salir (autoDispose): no queda la ubicación.
    await _tapText(tester, 'Nueva factura');
    expect(location.service.calls, 2);

    await app.dispose(tester);
  });
}

/// Igual que [_openCheck], pero la lectura queda pendiente hasta [gate].
Future<(AppTestHarness, LocationTestDoubles)> _openCheckPending(
  WidgetTester tester,
  Completer<void> gate,
) async {
  final location = LocationTestDoubles()..service.gate = gate;

  final app = AppTestHarness(
    extraOverrides: [...InvoiceTestDoubles().overrides, ...location.overrides],
  );
  await app.pumpApp(tester);

  await tester.enterText(_field('Correo'), 'prueba@example.com');
  await tester.enterText(_field('Contraseña'), 'clave_simulada');
  await _tapText(tester, 'Entrar');
  await _tapText(tester, 'Facturas');

  await tester.tap(find.text('Nueva factura'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.byType(InvoiceFormScreen), findsOneWidget);
  // El formulario aparece al cargar los catálogos y pide la ubicación en el
  // fotograma siguiente.
  await tester.pump();

  return (app, location);
}
