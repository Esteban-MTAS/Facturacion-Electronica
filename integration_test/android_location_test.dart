// FAC-002: ubicación real en un dispositivo o emulador Android.
//
// - El servicio de ubicación es el REAL (`geolocator`).
// - La autenticación y la API de facturas usan dobles: no se llama a la API.
// - La ubicación se pide al abrir «Nueva factura» (FAC-001).
// - El escenario lo prepara quien ejecuta la prueba (ver
//   docs/LOCATION_MODULE.md):
//
//     LOCATION_SCENARIO=granted   permiso concedido y GPS activo
//     LOCATION_SCENARIO=disabled  ubicación del sistema desactivada
//
//     flutter test integration_test/android_location_test.dart -d <id> `
//       --dart-define=LOCATION_SCENARIO=granted
//
// En el emulador, la posición se fija con `adb emu geo fix <lon> <lat>`; en
// un teléfono es la posición real y la prueba solo comprueba que es válida.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:facturacion_electronica/features/location/application/location_controller.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';
import 'package:facturacion_electronica/features/location/presentation/widgets/location_status_card.dart';
import 'package:facturacion_electronica/features/invoices/presentation/screens/invoice_form_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../test/support/app_test_harness.dart';
import '../test/support/invoice_test_doubles.dart';

const _scenario = String.fromEnvironment('LOCATION_SCENARIO');

/// Posición fijada en el emulador (opcional): `EXPECTED_LAT`/`EXPECTED_LON`.
const _expectedLat = String.fromEnvironment('EXPECTED_LAT');
const _expectedLon = String.fromEnvironment('EXPECTED_LON');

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
    bool Function() condition, {
    required ProviderContainer container,
    Duration timeout = const Duration(seconds: 50),
  }) async {
    final end = DateTime.now().add(timeout);

    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (condition()) return;
    }

    // Sin coordenadas: solo el estado y el error.
    final state = container.read(locationControllerProvider);
    debugPrint('[EVIDENCIA] tiempo-agotado');
    await tester.pump(const Duration(seconds: 3));
    fail(
      'Tiempo agotado esperando la ubicación '
      '(estado: ${state.status.name}, error: ${state.failure?.name})',
    );
  }

  /// La tarjeta de ubicación está al final del formulario: se desplaza
  /// hasta ella para la captura.
  Future<void> showCard(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(LocationStatusCard));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> hold(WidgetTester tester, String marker) async {
    debugPrint('[EVIDENCIA] $marker');
    final end = DateTime.now().add(_evidencePause);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<ProviderContainer> openCheck(WidgetTester tester) async {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeSessionRemoteDataSource(),
        ),
        authLogoutRemoteDataSourceProvider.overrideWithValue(
          FakeLogoutRemote(),
        ),
        ...InvoiceTestDoubles().overrides,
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
    await tester.tap(find.text('Nueva factura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(InvoiceFormScreen), findsOneWidget);

    return container;
  }

  testWidgets('Permiso concedido: ubicación real del GPS', (tester) async {
    final container = await openCheck(tester);

    LocationState state() => container.read(locationControllerProvider);

    await pumpUntil(
      tester,
      () =>
          state().status == LocationStatus.ready ||
          state().status == LocationStatus.failure,
      container: container,
    );

    expect(state().failure, isNull, reason: '${state().failure}');
    final location = state().location!;
    // Sin coordenadas en los logs: solo la precisión y si es aproximada.
    debugPrint(
      '[UBICACION] precision=${location.precisionMetros.round()} m '
      'aproximada=${location.aproximada}',
    );

    if (_expectedLat.isNotEmpty && _expectedLon.isNotEmpty) {
      expect(location.latitud, closeTo(double.parse(_expectedLat), 0.001));
      expect(location.longitud, closeTo(double.parse(_expectedLon), 0.001));
    }

    expect(find.byKey(const Key('location-ready')), findsOneWidget);
    await showCard(tester);
    await hold(tester, 'ubicacion');
  }, skip: _scenario != 'granted');

  testWidgets('Ubicación desactivada: error y acceso a los ajustes', (
    tester,
  ) async {
    final container = await openCheck(tester);

    await pumpUntil(
      tester,
      () =>
          container.read(locationControllerProvider).status ==
          LocationStatus.failure,
      container: container,
    );

    expect(
      container.read(locationControllerProvider).failure,
      LocationFailure.serviceDisabled,
    );
    expect(find.text(LocationFailure.serviceDisabled.message), findsOneWidget);
    expect(find.text('Activar ubicación'), findsOneWidget);
    await showCard(tester);
    await hold(tester, 'desactivada');
  }, skip: _scenario != 'disabled');
}
