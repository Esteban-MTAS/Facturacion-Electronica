import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

class FakeSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  int validationCalls = 0;

  ApiException? failure;

  @override
  Future<void> validateSession({required String token}) async {
    validationCalls++;

    if (failure != null) {
      throw failure!;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late AuthController controller;
  late FakeSessionRemoteDataSource remote;

  AuthSession createSession({bool debeCambiarClave = false}) {
    return AuthSession(
      token: '20240000.token_simulado',
      expira: DateTime.now().add(const Duration(hours: 1)),
      debeCambiarClave: debeCambiarClave,
      usuario: const AuthUser(
        id: 'usuario-001',
        correo: 'prueba@example.com',
        nombre: 'Usuario',
        apellido: 'Prueba',
        matricula: '20240000',
      ),
    );
  }

  AuthState currentState() {
    return container.read(authControllerProvider);
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});

    remote = FakeSessionRemoteDataSource();

    container = ProviderContainer(
      overrides: [
        authSessionRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );

    controller = container.read(authControllerProvider.notifier);
  });

  tearDown(() {
    container.dispose();
  });

  group('Restauración de sesión', () {
    test('Restaura una sesión válida después de reiniciar', () async {
      final previousContainer = ProviderContainer();

      try {
        await previousContainer
            .read(authLocalDataSourceProvider)
            .saveSession(createSession());
      } finally {
        previousContainer.dispose();
      }

      expect(container.read(apiSessionTokenProvider), isNull);

      await controller.restoreSession();

      expect(remote.validationCalls, 1);
      expect(currentState().status, AuthStatus.authenticated);
      expect(currentState().isAuthenticated, isTrue);

      expect(
        container.read(apiSessionTokenProvider),
        '20240000.token_simulado',
      );
    });

    test('No consume la API si no existe sesión guardada', () async {
      await controller.restoreSession();

      expect(remote.validationCalls, 0);
      expect(currentState().status, AuthStatus.initial);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
    });

    test('Conserva el cambio obligatorio de contraseña', () async {
      final local = container.read(authLocalDataSourceProvider);

      await local.saveSession(createSession(debeCambiarClave: true));

      await controller.restoreSession();

      expect(remote.validationCalls, 1);

      expect(currentState().status, AuthStatus.passwordChangeRequired);

      expect(currentState().requiresPasswordChange, isTrue);
      expect(currentState().isAuthenticated, isFalse);
      expect(container.read(apiSessionTokenProvider), isNotNull);
    });

    test('Elimina la sesión cuando el servidor devuelve 401', () async {
      final local = container.read(authLocalDataSourceProvider);

      await local.saveSession(createSession());

      remote.failure = const ApiException(
        message: 'Sesión inválida.',
        code: 'NO_AUTORIZADO',
        statusCode: 401,
      );

      await controller.restoreSession();

      expect(remote.validationCalls, 1);
      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'SESSION_EXPIRED');
      expect(currentState().isAuthenticated, isFalse);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(await local.readSession(), isNull);
    });

    test(
      'Conserva la sesión ante un error temporal y permite reintentar',
      () async {
        final local = container.read(authLocalDataSourceProvider);

        await local.saveSession(createSession());

        remote.failure = const ApiException(
          message: 'Servidor temporalmente no disponible.',
          code: 'SERVER_ERROR',
          statusCode: 503,
        );

        await controller.restoreSession();

        expect(currentState().status, AuthStatus.failure);
        expect(currentState().isAuthenticated, isFalse);
        expect(container.read(apiSessionTokenProvider), isNull);
        expect(await local.readSession(), isNotNull);

        remote.failure = null;

        await controller.restoreSession();

        expect(remote.validationCalls, 2);
        expect(currentState().isAuthenticated, isTrue);
        expect(container.read(apiSessionTokenProvider), isNotNull);
      },
    );
  });
}
