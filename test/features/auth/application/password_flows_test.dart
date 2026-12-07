// AUTH-003: lógica de recuperación y cambio de contraseña.
//
// Usa el arnés con almacenamiento en memoria y repositorio simulado: ninguna
// prueba llama a la API real ni usa credenciales reales.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';
import 'package:facturacion_electronica/features/auth/application/auth_validators.dart';
import 'package:facturacion_electronica/features/auth/application/password_change_controller.dart';
import 'package:facturacion_electronica/features/auth/application/password_recovery_controller.dart';

import '../../../support/app_test_harness.dart';
import '../../../support/auth_test_doubles.dart';

const _correo = 'prueba@example.com';
const _clave = 'clave_simulada';
const _nueva = 'clave_nueva_simulada';

const _sinConexion = ApiException(message: 'No se pudo establecer conexión.');

const _limite = ApiException(
  message: 'Demasiadas solicitudes. Intenta más tarde.',
  code: 'RATE_LIMIT',
  statusCode: 429,
  retryAfter: 42,
);

const _noAutorizado = ApiException(
  message: 'Autenticación no válida.',
  statusCode: 401,
  sessionInvalid: true,
);

class _Flows {
  final app = AppTestHarness();
  final List<AuthStatus> authStatuses = [];

  ProviderContainer get container => app.container;

  _Flows() {
    container.listen<AuthState>(
      authControllerProvider,
      (_, next) => authStatuses.add(next.status),
    );
    // Los providers autoDispose necesitan un oyente para mantenerse vivos.
    container.listen(passwordRecoveryControllerProvider, (_, _) {});
    container.listen(passwordChangeControllerProvider, (_, _) {});
  }

  AuthController get auth => container.read(authControllerProvider.notifier);
  AuthState get authState => container.read(authControllerProvider);

  PasswordRecoveryController get recovery =>
      container.read(passwordRecoveryControllerProvider.notifier);
  PasswordRecoveryState get recoveryState =>
      container.read(passwordRecoveryControllerProvider);

  PasswordChangeController get change =>
      container.read(passwordChangeControllerProvider.notifier);
  PasswordChangeState get changeState =>
      container.read(passwordChangeControllerProvider);

  Future<void> login({bool debeCambiarClave = false}) async {
    app.repository.debeCambiarClave = debeCambiarClave;
    await auth.login(correo: _correo, clave: _clave);
    authStatuses.clear();
  }

  Future<Map<String, dynamic>?> storedSession() async {
    final session = await container
        .read(authLocalDataSourceProvider)
        .readSession();

    if (session == null) return null;

    return {'debe_cambiar_clave': session.debeCambiarClave};
  }

  void dispose() => container.dispose();
}

void main() {
  group('Validadores AUTH-003', () {
    test('Contraseña actual obligatoria', () {
      expect(AuthValidators.claveActual(''), isNotNull);
      expect(AuthValidators.claveActual(null), isNotNull);
      expect(AuthValidators.claveActual('x'), isNull);
    });

    test('Nueva contraseña: obligatoria, mínimo 6 y distinta', () {
      expect(AuthValidators.claveNueva(''), isNotNull);
      expect(AuthValidators.claveNueva('12345'), isNotNull);
      expect(AuthValidators.claveNueva('123456'), isNull);
      expect(
        AuthValidators.claveNueva('123456', actual: '123456'),
        'La nueva contraseña debe ser distinta de la actual.',
      );
      expect(AuthValidators.claveNueva('123456', actual: 'abcdef'), isNull);
    });
  });

  group('Rutas de AUTH-003', () {
    const guard = AuthRouteGuard();

    AuthState authenticated({bool debeCambiarClave = false}) => AuthState(
      status: debeCambiarClave
          ? AuthStatus.passwordChangeRequired
          : AuthStatus.authenticated,
      session: fakeSession(debeCambiarClave: debeCambiarClave),
    );

    String? redirect(AuthState state, String location) =>
        guard.redirect(authState: state, restoring: false, location: location);

    test('La recuperación es pública', () {
      expect(redirect(const AuthState(), AuthRoutes.recoverPassword), isNull);
    });

    test('El cambio voluntario exige sesión', () {
      expect(
        redirect(const AuthState(), AuthRoutes.accountPassword),
        AuthRoutes.login,
      );
      expect(redirect(authenticated(), AuthRoutes.accountPassword), isNull);
    });

    test('Con cambio obligatorio no se accede a otras rutas', () {
      final state = authenticated(debeCambiarClave: true);

      for (final path in [
        AuthRoutes.home,
        AuthRoutes.accountPassword,
        AuthRoutes.recoverPassword,
        AuthRoutes.login,
      ]) {
        expect(redirect(state, path), AuthRoutes.changePassword, reason: path);
      }
      expect(redirect(state, AuthRoutes.changePassword), isNull);
    });

    test('Una sesión activa sale de la recuperación y del bloqueo', () {
      expect(
        redirect(authenticated(), AuthRoutes.recoverPassword),
        AuthRoutes.home,
      );
      expect(
        redirect(authenticated(), AuthRoutes.changePassword),
        AuthRoutes.home,
      );
    });
  });

  group('Recuperación de contraseña', () {
    late _Flows flows;

    setUp(() => flows = _Flows());
    tearDown(() => flows.dispose());

    test('Muestra la clave temporal sin guardarla en el dispositivo', () async {
      await flows.recovery.request(correo: ' $_correo ');

      final state = flows.recoveryState;
      expect(state.isSuccess, isTrue);
      expect(state.claveTemporal, fakeTemporaryPassword);
      expect(state.correo, _correo);
      expect(flows.app.repository.resetCalls, 1);
      expect(flows.app.storage.writes, isEmpty);
      expect(flows.app.storage.values, isEmpty);
      expect(state.toString(), isNot(contains(fakeTemporaryPassword)));
    });

    test('Un correo inválido no consume la API', () async {
      await flows.recovery.request(correo: 'correo-invalido');

      expect(flows.recoveryState.hasError, isTrue);
      expect(flows.recoveryState.errorCode, 'VALIDATION_ERROR');
      expect(flows.app.repository.resetCalls, 0);
    });

    test('Ignora solicitudes duplicadas', () async {
      final gate = Completer<void>();
      flows.app.repository.resetGate = gate;

      final first = flows.recovery.request(correo: _correo);
      await flows.recovery.request(correo: _correo);
      expect(flows.recoveryState.isLoading, isTrue);

      gate.complete();
      await first;

      // Con una clave ya generada tampoco se pide otra por accidente.
      await flows.recovery.request(correo: _correo);
      expect(flows.app.repository.resetCalls, 1);

      // «Solicitar otra» descarta la clave y permite repetir.
      flows.recovery.startOver();
      expect(flows.recoveryState.claveTemporal, isNull);
      await flows.recovery.request(correo: _correo);
      expect(flows.app.repository.resetCalls, 2);
    });

    test('Error de conexión', () async {
      flows.app.repository.resetFailure = _sinConexion;

      await flows.recovery.request(correo: _correo);

      expect(flows.recoveryState.hasError, isTrue);
      expect(flows.recoveryState.mensaje, 'No se pudo establecer conexión.');
      expect(flows.recoveryState.claveTemporal, isNull);
    });

    test('Límite de solicitudes (429) conserva la espera', () async {
      flows.app.repository.resetFailure = _limite;

      await flows.recovery.request(correo: _correo);

      expect(flows.recoveryState.hasError, isTrue);
      expect(flows.recoveryState.retryAfter, 42);
    });

    test('Entra con la clave temporal y exige el cambio', () async {
      flows.app.repository.debeCambiarClave = true;
      await flows.recovery.request(correo: _correo);

      await flows.recovery.loginWithTemporaryPassword();

      expect(flows.app.repository.loginCalls, 1);
      expect(flows.authState.requiresPasswordChange, isTrue);
    });

    test('La clave se descarta al salir de la pantalla', () async {
      // Contenedor propio, sin el oyente permanente de _Flows.
      final app = AppTestHarness();
      addTearDown(app.container.dispose);
      final container = app.container;

      final sub = container.listen(
        passwordRecoveryControllerProvider,
        (_, _) {},
      );
      await container
          .read(passwordRecoveryControllerProvider.notifier)
          .request(correo: _correo);
      expect(
        container.read(passwordRecoveryControllerProvider).claveTemporal,
        fakeTemporaryPassword,
      );

      // Sin oyentes (pantalla cerrada), el provider autoDispose se libera.
      sub.close();
      await container.pump();

      expect(
        container.read(passwordRecoveryControllerProvider).claveTemporal,
        isNull,
      );
    });
  });

  group('Cambio obligatorio', () {
    late _Flows flows;

    setUp(() => flows = _Flows());
    tearDown(() => flows.dispose());

    test('Éxito: conserva la sesión y quita la obligación', () async {
      await flows.login(debeCambiarClave: true);
      expect(flows.authState.requiresPasswordChange, isTrue);

      final outcome = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, PasswordChangeOutcome.sessionKept);
      expect(flows.app.repository.lastChangeToken, fakeToken);
      expect(flows.app.repository.lastChangeActual, isNull);
      expect(flows.app.repository.lastChangeNueva, _nueva);
      expect(flows.authState.isAuthenticated, isTrue);
      expect(flows.authState.session!.debeCambiarClave, isFalse);
      expect(flows.container.read(apiSessionTokenProvider), fakeToken);
      expect(await flows.storedSession(), {'debe_cambiar_clave': false});
      // El estado de acceso nunca pasa por «cargando»: sin redirecciones
      // intermedias.
      expect(flows.authStatuses, [AuthStatus.authenticated]);
    });

    test('Ninguna contraseña queda guardada en el dispositivo', () async {
      await flows.login(debeCambiarClave: true);

      await flows.change.submit(nueva: _nueva, confirmar: _nueva);

      final stored = flows.app.storage.values.values.join();
      expect(stored, isNot(contains(_nueva)));
      expect(stored, isNot(contains(_clave)));
    });

    test('Si el servidor cerró la sesión, pide iniciar sesión', () async {
      await flows.login(debeCambiarClave: true);
      flows.app.sessionRemote.failure = _noAutorizado;

      final outcome = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, PasswordChangeOutcome.reloginRequired);
      expect(flows.authState.session, isNull);
      expect(
        flows.authState.message,
        'Contraseña actualizada. Inicia sesión con tu nueva contraseña.',
      );
      expect(flows.container.read(apiSessionTokenProvider), isNull);
      expect(flows.app.storage.values, isEmpty);
      // No se revoca en remoto un token que el servidor ya rechazó.
      expect(flows.app.logoutRemote.revokedTokens, isEmpty);
    });

    test('Sin respuesta al verificar, conserva la sesión', () async {
      await flows.login(debeCambiarClave: true);
      flows.app.sessionRemote.failure = _sinConexion;

      final outcome = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, PasswordChangeOutcome.sessionKept);
      expect(flows.authState.isAuthenticated, isTrue);
    });

    test('Fallo del servidor: mantiene el bloqueo', () async {
      await flows.login(debeCambiarClave: true);
      flows.app.repository.changeFailure = const ApiException(
        message: 'La clave nueva no es válida.',
        statusCode: 400,
      );

      final outcome = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, isNull);
      expect(flows.changeState.hasError, isTrue);
      expect(flows.changeState.message, 'La clave nueva no es válida.');
      expect(flows.authState.requiresPasswordChange, isTrue);
      expect(await flows.storedSession(), {'debe_cambiar_clave': true});
      expect(flows.authStatuses, isEmpty);
    });

    test('Validación local sin consumir la API', () async {
      await flows.login(debeCambiarClave: true);

      await flows.change.submit(nueva: '123', confirmar: '123');
      expect(flows.changeState.errorCode, 'VALIDATION_ERROR');

      await flows.change.submit(nueva: _nueva, confirmar: 'otra_clave');
      expect(flows.changeState.message, 'Las contraseñas no coinciden.');

      expect(flows.app.repository.changeCalls, 0);
    });

    test('Ignora envíos duplicados', () async {
      await flows.login(debeCambiarClave: true);
      final gate = Completer<void>();
      flows.app.repository.changeGate = gate;

      final first = flows.change.submit(nueva: _nueva, confirmar: _nueva);
      final second = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(second, isNull);
      gate.complete();
      await first;

      expect(flows.app.repository.changeCalls, 1);
    });

    test('Sin sesión activa no se envía', () async {
      final outcome = await flows.change.submit(
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, isNull);
      expect(flows.changeState.errorCode, 'SESSION_REQUIRED');
      expect(flows.app.repository.changeCalls, 0);
    });
  });

  group('Cambio voluntario', () {
    late _Flows flows;

    setUp(() => flows = _Flows());
    tearDown(() => flows.dispose());

    test('Éxito: envía la contraseña actual y conserva la sesión', () async {
      await flows.login();

      final outcome = await flows.change.submit(
        actual: _clave,
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, PasswordChangeOutcome.sessionKept);
      expect(flows.app.repository.lastChangeActual, _clave);
      expect(flows.authState.isAuthenticated, isTrue);
      expect(flows.container.read(apiSessionTokenProvider), fakeToken);
      expect(flows.authStatuses, [AuthStatus.authenticated]);
    });

    test('Validaciones: actual obligatoria y nueva distinta', () async {
      await flows.login();

      await flows.change.submit(actual: '', nueva: _nueva, confirmar: _nueva);
      expect(flows.changeState.message, 'Introduce tu contraseña actual.');

      await flows.change.submit(
        actual: _clave,
        nueva: _clave,
        confirmar: _clave,
      );
      expect(
        flows.changeState.message,
        'La nueva contraseña debe ser distinta de la actual.',
      );

      expect(flows.app.repository.changeCalls, 0);
    });

    test('401 con la sesión vigente: contraseña actual incorrecta', () async {
      await flows.login();
      flows.app.repository.changeFailure = _noAutorizado;

      final outcome = await flows.change.submit(
        actual: 'clave_equivocada',
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, isNull);
      expect(flows.changeState.message, 'La contraseña actual no es correcta.');
      expect(flows.authState.isAuthenticated, isTrue);
      expect(flows.app.storage.values, isNotEmpty);
      // Se comprobó la sesión con GET /auth/me (1 llamada).
      expect(flows.app.sessionRemote.calls, 1);
    });

    test('401 con mensaje del servidor lo muestra tal cual', () async {
      await flows.login();
      flows.app.repository.changeFailure = const ApiException(
        message: 'Clave actual incorrecta',
        statusCode: 401,
        sessionInvalid: true,
      );

      await flows.change.submit(
        actual: 'clave_equivocada',
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(flows.changeState.message, 'Clave actual incorrecta');
    });

    test('401 con la sesión rechazada: vuelve al login', () async {
      await flows.login();
      flows.app.repository.changeFailure = _noAutorizado;
      flows.app.sessionRemote.failure = _noAutorizado;

      final outcome = await flows.change.submit(
        actual: _clave,
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(outcome, isNull);
      expect(flows.authState.errorCode, 'SESSION_EXPIRED');
      expect(flows.authState.session, isNull);
      expect(flows.container.read(apiSessionTokenProvider), isNull);
      expect(flows.app.storage.values, isEmpty);
    });

    test('429: informa la espera y conserva la sesión', () async {
      await flows.login();
      flows.app.repository.changeFailure = _limite;

      await flows.change.submit(
        actual: _clave,
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(flows.changeState.hasError, isTrue);
      expect(flows.changeState.retryAfter, 42);
      expect(flows.authState.isAuthenticated, isTrue);
      expect(flows.app.sessionRemote.calls, 0);
    });

    test('Error de conexión conserva la sesión', () async {
      await flows.login();
      flows.app.repository.changeFailure = _sinConexion;

      await flows.change.submit(
        actual: _clave,
        nueva: _nueva,
        confirmar: _nueva,
      );

      expect(flows.changeState.message, 'No se pudo establecer conexión.');
      expect(flows.authState.isAuthenticated, isTrue);
    });
  });

  group('Regresión de sesión (AUTH-002)', () {
    test('Tras el cambio obligatorio, un reinicio entra al inicio', () async {
      final flows = _Flows();
      await flows.login(debeCambiarClave: true);
      await flows.change.submit(nueva: _nueva, confirmar: _nueva);

      // Reinicio: nuevo contenedor con el mismo almacenamiento.
      final restarted = AppTestHarness();
      restarted.storage.values.addAll(flows.app.storage.values);
      flows.dispose();
      addTearDown(restarted.container.dispose);

      await restarted.container
          .read(authControllerProvider.notifier)
          .restoreSession();

      final state = restarted.container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.requiresPasswordChange, isFalse);
    });

    test('Sin completar el cambio, un reinicio vuelve a exigirlo', () async {
      final flows = _Flows();
      await flows.login(debeCambiarClave: true);

      final restarted = AppTestHarness();
      restarted.storage.values.addAll(flows.app.storage.values);
      flows.dispose();
      addTearDown(restarted.container.dispose);

      await restarted.container
          .read(authControllerProvider.notifier)
          .restoreSession();

      expect(
        restarted.container.read(authControllerProvider).requiresPasswordChange,
        isTrue,
      );
    });
  });
}
