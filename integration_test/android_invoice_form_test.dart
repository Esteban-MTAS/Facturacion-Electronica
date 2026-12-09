// FAC-001: formulario de factura en un dispositivo o emulador Android.
//
// - El GPS es el REAL (`geolocator`): hay que conceder el permiso antes
//   (ver docs/INVOICE_FORM.md).
// - La autenticación y la API de facturas usan dobles: no se llama a la API.
//   El cálculo real se prueba con test/features/invoices/data/
//   invoice_live_test.dart.
// - Comprueba que el formulario se dibuja sin desbordes en la pantalla del
//   teléfono y marca los momentos para las capturas (`[EVIDENCIA]`).
//
//     flutter test integration_test/android_invoice_form_test.dart -d <id>

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:facturacion_electronica/features/invoices/application/invoice_form_controller.dart';
import 'package:facturacion_electronica/features/invoices/domain/services/invoice_validator.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_form_screen.dart';
import 'package:facturacion_electronica/features/location/application/location_controller.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../test/support/app_test_harness.dart';
import '../test/support/invoice_test_doubles.dart';

/// Pausa visible para capturar la pantalla desde `adb` (evidencia).
const _evidencePause = Duration(seconds: 4);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService storage;

  Future<void> wipe() async {
    await storage.delete(key: AuthLocalDataSource.sessionKey);
    await storage.delete(key: AuthLocalDataSource.pendingTerminationKey);
  }

  setUp(() async {
    final container = ProviderContainer();
    storage = container.read(secureStorageServiceProvider);
    container.dispose();
    await wipe();
  });

  tearDown(wipe);

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition,
    String what,
  ) async {
    final end = DateTime.now().add(const Duration(seconds: 50));

    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (condition()) return;
    }

    fail('Tiempo agotado esperando $what');
  }

  Future<void> hold(WidgetTester tester, String marker) async {
    debugPrint('[EVIDENCIA] $marker');
    final end = DateTime.now().add(_evidencePause);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> show(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await show(tester, target);
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('Formulario de factura en Android con GPS real', (tester) async {
    final invoices = InvoiceTestDoubles();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeSessionRemoteDataSource(),
        ),
        authLogoutRemoteDataSourceProvider.overrideWithValue(
          FakeLogoutRemote(),
        ),
        ...invoices.overrides,
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FacturacionApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Correo'),
      'prueba@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contraseña'),
      'clave_simulada',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);

    await tester.tap(find.text('Facturas'));
    await tester.pumpAndSettle();
    await hold(tester, 'pestana');

    await tester.tap(find.text('Nueva factura'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(InvoiceFormScreen), findsOneWidget);

    // El formulario pide la ubicación real al abrirse.
    await pumpUntil(tester, () {
      final status = container.read(locationControllerProvider).status;
      return status == LocationStatus.ready || status == LocationStatus.failure;
    }, 'la ubicación');
    final location = container.read(locationControllerProvider);
    expect(location.failure, isNull, reason: '${location.failure}');
    await hold(tester, 'formulario');

    // Producto con descuento.
    await tapText(tester, 'Agregar producto o servicio');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descripción'),
      'Refresco 500 ml',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Cantidad'), '2');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio unitario'),
      '50',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descuento (opcional)'),
      '5',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);

    // «Listo» en el teclado guarda la línea y cierra el editor (en un
    // emulador lento, la animación de cierre puede tardar).
    await pumpUntil(
      tester,
      () => find.byKey(const Key('line-preview')).evaluate().isEmpty,
      'el cierre del editor',
    );
    expect(find.text('Refresco 500 ml'), findsOneWidget);

    // Servicio exento.
    await tapText(tester, 'Agregar producto o servicio');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Descripción'),
      'Instalación',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Cantidad'), '1');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio unitario'),
      '300',
    );
    await tapText(tester, 'Servicio');
    await tapText(tester, 'ITBIS 18% (estándar)');
    await tapText(tester, 'Exento de ITBIS');
    await hold(tester, 'editor');

    await tapText(tester, 'Agregar');
    await pumpUntil(
      tester,
      () => find.byKey(const Key('line-preview')).evaluate().isEmpty,
      'el cierre del editor',
    );

    await pumpUntil(
      tester,
      () =>
          container.read(invoiceFormControllerProvider).check.status ==
          ApiCheckStatus.ready,
      'el cálculo',
    );

    // 2 × 50 − 5 = 95.00 + 17.10 de ITBIS; 300.00 exento.
    final state = container.read(invoiceFormControllerProvider);
    expect(state.totals.total, 41210);
    expect(state.differences, isEmpty);

    await show(tester, find.byKey(const Key('api-check')));
    await hold(tester, 'totales');

    // Factura 31 sin cliente: la lista de pendientes lo indica.
    await tapText(tester, '31 · Crédito fiscal');
    await show(tester, find.byKey(const Key('invoice-readiness')));
    expect(find.text('• ${InvoiceValidator.rncRequired31}'), findsOneWidget);
    await hold(tester, 'pendientes');
  });
}
