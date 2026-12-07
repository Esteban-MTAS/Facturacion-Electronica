import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import '../../../support/auth_test_doubles.dart';

class CountingSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  int calls = 0;

  ApiException? failure;

  @override
  Future<void> validateSession({required String token}) async {
    calls++;

    if (failure != null) {
      throw failure!;
    }
  }
}

void main() {
  const guard = AuthRouteGuard();

  final authenticated = AuthState(
    status: AuthStatus.authenticated,
    session: fakeSession(),
  );

  final passwordChange = AuthState(
    status: AuthStatus.passwordChangeRequired,
    session: fakeSession(debeCambiarClave: true),
  );

  const loggedOut = AuthState();

  const expired = AuthState(
    status: AuthStatus.failure,
    errorCode: 'SESSION_EXPIRED',
  );

  String? redirect(AuthState state, String location, {bool restoring = false}) {
    return guard.redirect(
      authState: state,
      restoring: restoring,
      location: location,
    );
  }

  group('Protección de rutas', () {
    test('Durante la restauración solo se muestra la carga', () {
      expect(redirect(loggedOut, '/', restoring: true), AuthRoutes.splash);
      expect(
        redirect(authenticated, '/facturas', restoring: true),
        AuthRoutes.splash,
      );
      expect(redirect(loggedOut, AuthRoutes.splash, restoring: true), isNull);
    });

    test('Sin sesión redirige al login y permite rutas públicas', () {
      expect(redirect(loggedOut, '/'), AuthRoutes.login);
      expect(redirect(loggedOut, '/facturas?pagina=2'), AuthRoutes.login);
      expect(redirect(loggedOut, AuthRoutes.splash), AuthRoutes.login);
      expect(redirect(loggedOut, AuthRoutes.login), isNull);
      expect(redirect(loggedOut, AuthRoutes.register), isNull);
    });

    test('Una sesión expirada o con 401 regresa al login', () {
      expect(redirect(expired, '/clientes'), AuthRoutes.login);

      final staleSession = AuthState(
        status: AuthStatus.authenticated,
        session: fakeSession(validFor: const Duration(seconds: -1)),
      );

      expect(redirect(staleSession, '/clientes'), AuthRoutes.login);
    });

    test('El cambio obligatorio de contraseña bloquea el acceso', () {
      expect(redirect(passwordChange, '/'), AuthRoutes.changePassword);
      expect(redirect(passwordChange, '/facturas'), AuthRoutes.changePassword);
      expect(
        redirect(passwordChange, AuthRoutes.login),
        AuthRoutes.changePassword,
      );
      expect(redirect(passwordChange, AuthRoutes.changePassword), isNull);
    });

    test('Con sesión activa evita las pantallas públicas', () {
      expect(redirect(authenticated, AuthRoutes.login), AuthRoutes.home);
      expect(redirect(authenticated, AuthRoutes.splash), AuthRoutes.home);
      expect(
        redirect(authenticated, AuthRoutes.changePassword),
        AuthRoutes.home,
      );
      expect(redirect(authenticated, '/facturas'), isNull);
      expect(redirect(authenticated, '/'), isNull);
    });

    test('Admite rutas personalizadas para la integración con UI-001', () {
      const custom = AuthRouteGuard(
        login: '/acceso',
        publicRoutes: {'/acceso', '/recuperar'},
      );

      expect(
        custom.redirect(
          authState: loggedOut,
          restoring: false,
          location: '/dashboard',
        ),
        '/acceso',
      );
      expect(
        custom.redirect(
          authState: loggedOut,
          restoring: false,
          location: '/recuperar',
        ),
        isNull,
      );
    });
  });

  group('Arranque y refresco del router', () {
    late ProviderContainer container;
    late CountingSessionRemoteDataSource remote;
    late ControllableSecureStorage storage;

    setUp(() {
      storage = ControllableSecureStorage();
      remote = CountingSessionRemoteDataSource();

      container = ProviderContainer(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authSessionRemoteDataSourceProvider.overrideWithValue(remote),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('Restaura la sesión una sola vez al arrancar', () async {
      await container
          .read(authLocalDataSourceProvider)
          .saveSession(fakeSession());

      final subscription = container.listen(authRestoringProvider, (_, _) {});

      expect(container.read(authRestoringProvider), isTrue);

      await container.read(authBootstrapProvider.future);
      await container.read(authBootstrapProvider.future);

      expect(remote.calls, 1);
      expect(container.read(authRestoringProvider), isFalse);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      subscription.close();
    });

    test('Notifica al router cuando cambia la sesión', () async {
      await container
          .read(authLocalDataSourceProvider)
          .saveSession(fakeSession());

      final refresh = container.read(authRouterRefreshProvider);

      var notifications = 0;
      refresh.addListener(() => notifications++);

      await container.read(authBootstrapProvider.future);

      expect(notifications, greaterThan(0));

      final before = notifications;

      await container
          .read(authControllerProvider.notifier)
          .invalidateSession(token: fakeToken);

      expect(notifications, greaterThan(before));
      expect(
        guard.redirect(
          authState: container.read(authControllerProvider),
          restoring: container.read(authRestoringProvider),
          location: '/facturas',
        ),
        AuthRoutes.login,
      );
    });
  });
}
