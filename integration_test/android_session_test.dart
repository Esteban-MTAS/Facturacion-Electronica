// Pruebas en dispositivo o emulador Android (DEV-003).
//
// Usan el almacenamiento seguro REAL (flutter_secure_storage con Android
// Keystore). La API se sustituye por dobles: no se realizan llamadas de red
// ni se necesitan credenciales.
//
// Ejecución:
//   flutter test integration_test -d <id-del-dispositivo>

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/login_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/splash_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../test/support/app_test_harness.dart';
import '../test/support/auth_test_doubles.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorageService storage;
  late AuthLocalDataSource local;

  Future<void> wipe() async {
    await storage.delete(key: AuthLocalDataSource.sessionKey);
    await storage.delete(key: AuthLocalDataSource.pendingTerminationKey);
  }

  setUp(() async {
    final container = ProviderContainer();
    storage = container.read(secureStorageServiceProvider);
    container.dispose();

    local = AuthLocalDataSource(storage);
    await wipe();
  });

  tearDown(wipe);

  /// Contenedor con el almacenamiento real y la API simulada.
  ProviderContainer appContainer({
    FakeAuthRepository? repository,
    FakeSessionRemoteDataSource? sessionRemote,
    FakeLogoutRemote? logoutRemote,
    String matricula = '20240000',
  }) {
    return ProviderContainer(
      overrides: [
        apiMatriculaProvider.overrideWithValue(matricula),
        authRepositoryProvider.overrideWithValue(
          repository ?? FakeAuthRepository(),
        ),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          sessionRemote ?? FakeSessionRemoteDataSource(),
        ),
        authLogoutRemoteDataSourceProvider.overrideWithValue(
          logoutRemote ?? FakeLogoutRemote(),
        ),
      ],
    );
  }

  Future<void> pump(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FacturacionApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Simula cerrar la aplicación: desmonta y libera el contenedor.
  Future<void> close(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  group('Android Keystore', () {
    testWidgets('Guarda, lee y elimina la sesión cifrada', (tester) async {
      await local.saveSession(fakeSession());

      final stored = await local.readSession();
      expect(stored?.token, fakeToken);
      expect(stored?.usuario.correo, 'prueba@example.com');

      await local.clearSession();
      expect(await local.readSession(), isNull);
    });

    testWidgets('Guarda y elimina la marca de cierre pendiente', (
      tester,
    ) async {
      await local.markPendingTermination(
        PendingTermination(
          token: fakeToken,
          expira: DateTime.now().add(const Duration(hours: 1)),
          remoteConfirmed: false,
        ),
      );

      final pending = await local.readPendingTermination();
      expect(pending?.blocks(fakeToken), isTrue);

      await local.clearPendingTermination();
      expect(await local.readPendingTermination(), isNull);
    });
  });

  group('Ciclo de vida de la sesión con almacenamiento real', () {
    testWidgets('Login, cierre de la app y restauración', (tester) async {
      // 1. Primer arranque: login.
      final first = appContainer();
      await pump(tester, first);
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo'),
        'prueba@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'),
        'clave_simulada',
      );
      await tapText(tester, 'Entrar');

      expect(find.byType(MainShell), findsOneWidget);
      expect(await local.readSession(), isNotNull);

      await close(tester, first);

      // 2. Nuevo arranque: la sesión se restaura desde el Keystore.
      final remote = FakeSessionRemoteDataSource();
      final second = appContainer(sessionRemote: remote);
      await pump(tester, second);

      expect(find.byType(MainShell), findsOneWidget);
      expect(remote.calls, 1);

      // 3. Logout: elimina el token del Keystore.
      final logoutRemote = FakeLogoutRemote();
      await close(tester, second);
      final third = appContainer(logoutRemote: logoutRemote);
      await pump(tester, third);

      await tapText(tester, 'Perfil');
      await tapText(tester, 'Cerrar sesión');
      await tapText(tester, 'Cerrar sesión');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(logoutRemote.revokedTokens, [fakeToken]);
      expect(await local.readSession(), isNull);

      await close(tester, third);

      // 4. Tras el logout, un nuevo arranque muestra el login.
      final fourth = appContainer();
      await pump(tester, fourth);
      expect(find.byType(LoginScreen), findsOneWidget);
      await close(tester, fourth);
    });

    testWidgets('Sin conexión conserva la sesión y permite reintentar', (
      tester,
    ) async {
      await local.saveSession(fakeSession());

      final remote = FakeSessionRemoteDataSource()
        ..failure = const ApiException(
          message: 'No se pudo establecer conexión.',
        );
      final container = appContainer(sessionRemote: remote);
      await pump(tester, container);

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(await local.readSession(), isNotNull);

      remote.failure = null;
      await tapText(tester, 'Reintentar');

      expect(find.byType(MainShell), findsOneWidget);

      await close(tester, container);
    });

    testWidgets('Una sesión rechazada (401) se elimina del Keystore', (
      tester,
    ) async {
      await local.saveSession(fakeSession());

      final remote = FakeSessionRemoteDataSource()
        ..failure = const ApiException(
          message: 'Autenticación no válida.',
          statusCode: 401,
          sessionInvalid: true,
        );
      final container = appContainer(sessionRemote: remote);
      await pump(tester, container);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(await local.readSession(), isNull);
      expect(await local.readPendingTermination(), isNull);

      await close(tester, container);
    });
  });

  group('Configuración', () {
    testWidgets('Sin matrícula avisa y no envía la solicitud', (tester) async {
      // Repositorio real (Dio + interceptores) con la matrícula vacía: el
      // interceptor rechaza la solicitud antes de que salga del dispositivo.
      final container = ProviderContainer(
        overrides: [apiMatriculaProvider.overrideWithValue('')],
      );
      await pump(tester, container);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo'),
        'prueba@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'),
        'clave_simulada',
      );
      await tapText(tester, 'Entrar');

      expect(
        find.text(
          'Esta versión de la aplicación no tiene configurada la matrícula '
          'de la API.',
        ),
        findsOneWidget,
      );
      expect(await local.readSession(), isNull);

      await close(tester, container);
    });
  });
}
