import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/app/routes/app_router.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/login_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/password_change_required_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/register_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/splash_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';
import '../support/auth_test_doubles.dart';

const _correo = 'prueba@example.com';
const _clave = 'clave_simulada';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;

  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(_field('Correo'), _correo);
  await tester.enterText(_field('Contraseña'), _clave);
  await _tapText(tester, 'Entrar');
}

String? _location(AppTestHarness app) {
  return app.container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .uri
      .path;
}

void main() {
  group('Arranque y restauración', () {
    testWidgets('Sin sesión guardada muestra el login', (tester) async {
      final app = AppTestHarness();

      await app.pumpApp(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(_location(app), AuthRoutes.login);
      expect(app.sessionRemote.calls, 0);

      await app.dispose(tester);
    });

    testWidgets('Restaura una sesión guardada y entra al inicio', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());

      await app.pumpApp(tester);

      expect(find.byType(MainShell), findsOneWidget);
      expect(_location(app), AuthRoutes.home);
      expect(app.sessionRemote.calls, 1);
      expect(app.container.read(apiSessionTokenProvider), fakeToken);

      await app.dispose(tester);
    });

    testWidgets('Una sesión rechazada al restaurar vuelve al login', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      app.sessionRemote.failure = const ApiException(
        message: 'Autenticación no válida.',
        statusCode: 401,
        sessionInvalid: true,
      );

      await app.pumpApp(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Tu sesión ha expirado. Inicia sesión nuevamente.'),
        findsOneWidget,
      );
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });

    testWidgets('Sin conexión conserva la sesión y permite reintentar', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      app.sessionRemote.failure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );

      await app.pumpApp(tester);

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('No se pudo establecer conexión.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(app.storage.values, isNotEmpty);
      expect(app.container.read(apiSessionTokenProvider), isNull);

      // Las rutas protegidas siguen bloqueadas mientras no se verifique.
      app.container.read(appRouterProvider).go(AuthRoutes.home);
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsOneWidget);

      app.sessionRemote.failure = null;
      await _tapText(tester, 'Reintentar');

      expect(find.byType(MainShell), findsOneWidget);
      expect(app.sessionRemote.calls, 2);

      await app.dispose(tester);
    });

    testWidgets('Sin conexión permite cerrar la sesión guardada', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      app.sessionRemote.failure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );
      app.logoutRemote.failure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );

      await app.pumpApp(tester);
      await _tapText(tester, 'Cerrar sesión');
      await _tapText(tester, 'Cerrar sesión');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(app.storage.values, isEmpty);
      expect(app.logoutRemote.revokedTokens, [fakeToken]);

      await app.dispose(tester);
    });
  });

  group('Inicio de sesión y registro', () {
    testWidgets('Un login correcto navega al inicio y guarda la sesión', (
      tester,
    ) async {
      final app = AppTestHarness();

      await app.pumpApp(tester);
      await _login(tester);

      expect(find.byType(MainShell), findsOneWidget);
      expect(app.repository.loginCalls, 1);
      expect(app.storage.values, isNotEmpty);
      expect(app.container.read(apiSessionTokenProvider), fakeToken);

      await app.dispose(tester);
    });

    testWidgets('Un error de credenciales se muestra una sola vez', (
      tester,
    ) async {
      final app = AppTestHarness();
      app.repository.loginFailure = const ApiException(
        message: 'Correo o contraseña incorrectos.',
        statusCode: 401,
      );

      await app.pumpApp(tester);
      await _login(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });

    testWidgets('HTTP 429 informa el tiempo de espera', (tester) async {
      final app = AppTestHarness();
      app.repository.loginFailure = const ApiException(
        message: 'Demasiadas solicitudes. Intenta más tarde.',
        code: 'RATE_LIMIT',
        statusCode: 429,
        retryAfter: 45,
      );

      await app.pumpApp(tester);
      await _login(tester);

      expect(
        find.text(
          'Demasiadas solicitudes. Intenta más tarde. '
          'Podrás reintentar en 45 s.',
        ),
        findsOneWidget,
      );

      await app.dispose(tester);
    });

    testWidgets('El formulario inválido no consume la API', (tester) async {
      final app = AppTestHarness();

      await app.pumpApp(tester);
      await _tapText(tester, 'Entrar');

      expect(find.text('El correo es obligatorio.'), findsOneWidget);
      expect(find.text('La contraseña es obligatoria.'), findsOneWidget);
      expect(app.repository.loginCalls, 0);

      await app.dispose(tester);
    });

    Future<void> fillRegister(WidgetTester tester) async {
      await _tapText(tester, '¿No tienes cuenta? Regístrate');

      await tester.enterText(_field('Nombre'), 'Usuario');
      await tester.enterText(_field('Apellido'), 'Prueba');
      await tester.enterText(_field('Correo'), _correo);
      await tester.enterText(_field('Contraseña'), _clave);
      await tester.enterText(_field('Confirmar contraseña'), _clave);
      await _tapText(tester, 'Registrarme');
    }

    testWidgets('Un error de registro no se duplica', (tester) async {
      final app = AppTestHarness();
      app.repository.registerFailure = const ApiException(
        message: 'El correo ya está registrado.',
        statusCode: 409,
      );

      await app.pumpApp(tester);
      await fillRegister(tester);

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('El correo ya está registrado.'), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Un registro correcto vuelve al login', (tester) async {
      final app = AppTestHarness();

      await app.pumpApp(tester);
      await fillRegister(tester);

      expect(app.repository.registerCalls, 1);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(RegisterScreen), findsNothing);
      expect(find.text('Usuario registrado correctamente.'), findsOneWidget);
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });
  });

  group('Sesión activa', () {
    testWidgets('Las rutas protegidas exigen sesión', (tester) async {
      final app = AppTestHarness();

      await app.pumpApp(tester);

      app.container.read(appRouterProvider).go(AuthRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('HTTP 401 en una solicitud con sesión vuelve al login', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      await app.pumpApp(tester);

      expect(find.byType(MainShell), findsOneWidget);

      final adapter = RecordingAdapter()..statusByPath['/clientes'] = 401;
      final dio = app.container.read(apiClientProvider)
        ..httpClientAdapter = adapter;

      await tester.runAsync(() async {
        try {
          await dio.get<dynamic>(
            '/clientes',
            options: ApiAuth.options(ApiAuthMode.session),
          );
        } on DioException {
          // Se espera el rechazo por HTTP 401.
        }
      });
      await tester.pumpAndSettle();

      expect(adapter.requestsTo('/clientes'), hasLength(1));
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Tu sesión ha expirado. Inicia sesión nuevamente.'),
        findsOneWidget,
      );
      expect(app.container.read(apiSessionTokenProvider), isNull);
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });

    testWidgets('El logout pide confirmación y elimina el token', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      await app.pumpApp(tester);

      await _tapText(tester, 'Perfil');
      expect(find.textContaining(_correo), findsOneWidget);

      // Cancelar conserva la sesión.
      await _tapText(tester, 'Cerrar sesión');
      await _tapText(tester, 'Cancelar');
      expect(find.byType(MainShell), findsOneWidget);
      expect(app.logoutRemote.revokedTokens, isEmpty);

      await _tapText(tester, 'Cerrar sesión');
      await _tapText(tester, 'Cerrar sesión');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Sesión cerrada correctamente.'), findsOneWidget);
      expect(app.logoutRemote.revokedTokens, [fakeToken]);
      expect(app.container.read(apiSessionTokenProvider), isNull);
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });

    testWidgets('El cambio obligatorio de contraseña bloquea el acceso', (
      tester,
    ) async {
      final app = AppTestHarness();
      app.repository.debeCambiarClave = true;

      await app.pumpApp(tester);
      await _login(tester);

      expect(find.byType(PasswordChangeRequiredScreen), findsOneWidget);

      app.container.read(appRouterProvider).go(AuthRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(PasswordChangeRequiredScreen), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);

      await _tapText(tester, 'Cerrar sesión');
      await _tapText(tester, 'Cerrar sesión');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(app.storage.values, isEmpty);
      expect(
        app.container.read(authControllerProvider).requiresPasswordChange,
        isFalse,
      );

      await app.dispose(tester);
    });
  });
}
