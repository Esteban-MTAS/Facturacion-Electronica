// AUTH-003: pruebas de widget con la aplicación completa.
//
// Almacenamiento en memoria y API simulada: ninguna llamada real.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/app/routes/app_router.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/change_password_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/login_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/password_change_required_screen.dart';
import 'package:facturacion_electronica/features/auth/presentation/screens/password_recovery_screen.dart';
import 'package:facturacion_electronica/shared/navigation/main_shell.dart';

import '../support/app_test_harness.dart';
import '../support/auth_test_doubles.dart';

const _correo = 'prueba@example.com';
const _clave = 'clave_simulada';
const _nueva = 'clave_nueva_simulada';
const _actualizada = 'Contraseña actualizada correctamente.';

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

Future<void> _go(WidgetTester tester, AppTestHarness app, String path) async {
  app.container.read(appRouterProvider).go(path);
  await tester.pumpAndSettle();
}

Future<void> _fillNewPassword(WidgetTester tester, {String? actual}) async {
  if (actual != null) {
    await tester.enterText(_field('Contraseña actual'), actual);
  }
  await tester.enterText(_field('Nueva contraseña'), _nueva);
  await tester.enterText(_field('Confirmar nueva contraseña'), _nueva);
}

void main() {
  group('Recuperación de contraseña', () {
    testWidgets(
      'Del login a la clave temporal, el cambio obligatorio y el inicio',
      (tester) async {
        final app = AppTestHarness();
        app.repository.debeCambiarClave = true;
        await app.pumpApp(tester);

        // El correo escrito en el login se reutiliza.
        await tester.enterText(_field('Correo'), _correo);
        await _tapText(tester, '¿Olvidaste tu contraseña?');

        expect(find.byType(PasswordRecoveryScreen), findsOneWidget);
        expect(find.text(_correo), findsOneWidget);

        await _tapText(tester, 'Obtener clave temporal');

        expect(app.repository.resetCalls, 1);
        expect(find.text(fakeTemporaryPassword), findsOneWidget);
        expect(find.textContaining('1 hora'), findsOneWidget);

        // Se puede ocultar y volver a mostrar.
        await tester.tap(find.byTooltip('Ocultar clave'));
        await tester.pump();
        expect(find.text(fakeTemporaryPassword), findsNothing);
        await tester.tap(find.byTooltip('Mostrar clave'));
        await tester.pump();
        expect(find.text(fakeTemporaryPassword), findsOneWidget);

        await _tapText(tester, 'Entrar con la clave temporal');

        expect(app.repository.loginCalls, 1);
        expect(find.byType(PasswordChangeRequiredScreen), findsOneWidget);
        expect(_location(app), AuthRoutes.changePassword);
        // La clave temporal ya no está en pantalla.
        expect(find.text(fakeTemporaryPassword), findsNothing);

        await _fillNewPassword(tester);
        await _tapText(tester, 'Guardar contraseña');

        expect(app.repository.changeCalls, 1);
        expect(app.repository.lastChangeActual, isNull);
        expect(find.byType(MainShell), findsOneWidget);
        expect(_location(app), AuthRoutes.home);
        expect(find.text(_actualizada), findsOneWidget);

        await app.dispose(tester);
      },
    );

    testWidgets('Correo no registrado: aviso y formulario disponible', (
      tester,
    ) async {
      final app = AppTestHarness();
      app.repository.resetFailure = const ApiException(
        message: 'Correo no registrado',
        statusCode: 404,
      );
      await app.pumpApp(tester);

      await _tapText(tester, '¿Olvidaste tu contraseña?');
      await tester.enterText(_field('Correo'), _correo);
      await _tapText(tester, 'Obtener clave temporal');

      expect(find.text('Correo no registrado'), findsOneWidget);
      expect(find.text('Obtener clave temporal'), findsOneWidget);
      expect(find.text(fakeTemporaryPassword), findsNothing);

      await app.dispose(tester);
    });

    testWidgets('429: el aviso incluye la espera', (tester) async {
      final app = AppTestHarness();
      app.repository.resetFailure = const ApiException(
        message: 'Demasiadas solicitudes. Intenta más tarde.',
        code: 'RATE_LIMIT',
        statusCode: 429,
        retryAfter: 42,
      );
      await app.pumpApp(tester);

      await _tapText(tester, '¿Olvidaste tu contraseña?');
      await tester.enterText(_field('Correo'), _correo);
      await _tapText(tester, 'Obtener clave temporal');

      expect(
        find.text(
          'Demasiadas solicitudes. Intenta más tarde. '
          'Podrás reintentar en 42 s.',
        ),
        findsOneWidget,
      );

      await app.dispose(tester);
    });

    testWidgets('Correo inválido: validación sin llamar a la API', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.pumpApp(tester);

      await _tapText(tester, '¿Olvidaste tu contraseña?');
      await tester.enterText(_field('Correo'), 'correo-invalido');
      await _tapText(tester, 'Obtener clave temporal');

      expect(find.text('Introduce un correo válido.'), findsOneWidget);
      expect(app.repository.resetCalls, 0);

      await app.dispose(tester);
    });

    testWidgets('«Volver al inicio de sesión» regresa al login', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.pumpApp(tester);

      await _tapText(tester, '¿Olvidaste tu contraseña?');
      await _tapText(tester, 'Volver al inicio de sesión');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(PasswordRecoveryScreen), findsNothing);

      await app.dispose(tester);
    });
  });

  group('Cambio obligatorio', () {
    testWidgets('Bloquea las rutas protegidas hasta cambiar la contraseña', (
      tester,
    ) async {
      final app = AppTestHarness();
      app.repository.debeCambiarClave = true;
      await app.pumpApp(tester);
      await _login(tester);

      for (final path in [
        AuthRoutes.home,
        AuthRoutes.accountPassword,
        AuthRoutes.recoverPassword,
      ]) {
        await _go(tester, app, path);
        expect(_location(app), AuthRoutes.changePassword, reason: path);
        expect(find.byType(MainShell), findsNothing);
      }

      await app.dispose(tester);
    });

    testWidgets('Una sesión restaurada con la obligación vuelve al bloqueo', (
      tester,
    ) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession(debeCambiarClave: true));
      await app.pumpApp(tester);

      expect(find.byType(PasswordChangeRequiredScreen), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Las contraseñas deben coincidir', (tester) async {
      final app = AppTestHarness();
      app.repository.debeCambiarClave = true;
      await app.pumpApp(tester);
      await _login(tester);

      await tester.enterText(_field('Nueva contraseña'), _nueva);
      await tester.enterText(_field('Confirmar nueva contraseña'), 'otra');
      await _tapText(tester, 'Guardar contraseña');

      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(app.repository.changeCalls, 0);

      await app.dispose(tester);
    });

    testWidgets('Fallo del servidor: aviso y sigue bloqueado', (tester) async {
      final app = AppTestHarness();
      app.repository.debeCambiarClave = true;
      app.repository.changeFailure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );
      await app.pumpApp(tester);
      await _login(tester);

      await _fillNewPassword(tester);
      await _tapText(tester, 'Guardar contraseña');

      expect(find.text('No se pudo establecer conexión.'), findsOneWidget);
      expect(find.byType(PasswordChangeRequiredScreen), findsOneWidget);

      await app.dispose(tester);
    });

    testWidgets('Si el servidor cierra la sesión, vuelve al login', (
      tester,
    ) async {
      final app = AppTestHarness();
      app.repository.debeCambiarClave = true;
      await app.pumpApp(tester);
      await _login(tester);

      app.sessionRemote.failure = const ApiException(
        message: 'Autenticación no válida.',
        statusCode: 401,
        sessionInvalid: true,
      );

      await _fillNewPassword(tester);
      await _tapText(tester, 'Guardar contraseña');

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text(
          'Contraseña actualizada. Inicia sesión con tu nueva contraseña.',
        ),
        findsOneWidget,
      );
      expect(find.text(_actualizada), findsNothing);
      expect(app.storage.values, isEmpty);

      await app.dispose(tester);
    });
  });

  group('Cambio voluntario', () {
    Future<AppTestHarness> openChangeScreen(WidgetTester tester) async {
      final app = AppTestHarness();
      await app.saveStoredSession(fakeSession());
      await app.pumpApp(tester);

      await _tapText(tester, 'Perfil');
      await _tapText(tester, 'Cambiar contraseña');

      // Tras `push`, `currentConfiguration.uri` informa la ruta base; se
      // comprueba la pantalla visible.
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);

      return app;
    }

    testWidgets('Éxito: vuelve al inicio con la sesión activa', (tester) async {
      final app = await openChangeScreen(tester);

      await _fillNewPassword(tester, actual: _clave);
      await _tapText(tester, 'Guardar contraseña');

      expect(app.repository.lastChangeActual, _clave);
      expect(find.byType(MainShell), findsOneWidget);
      expect(find.text(_actualizada), findsOneWidget);
      expect(app.container.read(apiSessionTokenProvider), fakeToken);

      await app.dispose(tester);
    });

    testWidgets('Contraseña actual incorrecta: aviso y sigue en la pantalla', (
      tester,
    ) async {
      final app = await openChangeScreen(tester);
      app.repository.changeFailure = const ApiException(
        message: 'Autenticación no válida.',
        statusCode: 401,
        sessionInvalid: true,
      );

      await _fillNewPassword(tester, actual: 'clave_equivocada');
      await _tapText(tester, 'Guardar contraseña');

      expect(find.text('La contraseña actual no es correcta.'), findsOneWidget);
      expect(find.byType(ChangePasswordScreen), findsOneWidget);
      expect(
        app.container.read(authControllerProvider).isAuthenticated,
        isTrue,
      );

      await app.dispose(tester);
    });

    testWidgets('Cancelar vuelve al inicio sin llamar a la API', (
      tester,
    ) async {
      final app = await openChangeScreen(tester);

      await _tapText(tester, 'Cancelar');

      expect(find.byType(MainShell), findsOneWidget);
      expect(app.repository.changeCalls, 0);

      await app.dispose(tester);
    });

    testWidgets('Sin sesión la ruta lleva al login', (tester) async {
      final app = AppTestHarness();
      await app.pumpApp(tester);

      await _go(tester, app, AuthRoutes.accountPassword);

      expect(find.byType(LoginScreen), findsOneWidget);

      await app.dispose(tester);
    });
  });
}
