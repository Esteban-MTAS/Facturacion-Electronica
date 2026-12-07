import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/password_reset.dart';
import 'package:facturacion_electronica/features/auth/domain/repositories/auth_repository.dart';

class FakeSecureStorage implements SecureStorageService {
  final Map<String, String> values = {};

  bool failWrites = false;

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrites) {
      throw StateError('Error simulado de almacenamiento.');
    }

    values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async {
    return values[key];
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

/// Evita llamadas reales: la revocación por fallo de almacenamiento (SEC-001)
/// consume `POST /auth/logout`.
class FakeLogoutRemoteDataSource implements AuthLogoutRemoteDataSource {
  final List<String> revokedTokens = [];

  ApiException? failure;

  @override
  Future<void> logout({required String token}) async {
    revokedTokens.add(token);

    if (failure != null) {
      throw failure!;
    }
  }
}

class FakeAuthRepository implements AuthRepository {
  int registerCalls = 0;
  int loginCalls = 0;

  ApiException? failure;

  bool debeCambiarClave = false;
  bool expiredSession = false;

  Completer<AuthSession>? pendingLogin;

  final user = const AuthUser(
    id: 'usuario-001',
    correo: 'prueba@example.com',
    nombre: 'Usuario',
    apellido: 'Prueba',
    matricula: '20240000',
  );

  @override
  Future<AuthUser> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
  }) async {
    registerCalls++;

    if (failure != null) {
      throw failure!;
    }

    return user;
  }

  @override
  Future<AuthSession> login({
    required String correo,
    required String clave,
  }) async {
    loginCalls++;

    if (failure != null) {
      throw failure!;
    }

    if (pendingLogin != null) {
      return pendingLogin!.future;
    }

    return createSession();
  }

  // AUTH-003: no se usan en estas pruebas.
  @override
  Future<PasswordReset> resetPassword({required String correo}) {
    throw UnimplementedError();
  }

  @override
  Future<void> changePassword({
    required String token,
    required String nueva,
    String? actual,
  }) {
    throw UnimplementedError();
  }

  AuthSession createSession() {
    return AuthSession(
      token: '20240000.token_simulado',
      expira: expiredSession
          ? DateTime.now().subtract(const Duration(hours: 1))
          : DateTime.now().add(const Duration(hours: 1)),
      debeCambiarClave: debeCambiarClave,
      usuario: user,
    );
  }
}

void main() {
  late ProviderContainer container;
  late FakeAuthRepository repository;
  late FakeSecureStorage storage;
  late FakeLogoutRemoteDataSource logoutRemote;
  late AuthController controller;

  const correo = 'prueba@example.com';
  const clave = 'clave_simulada';

  AuthState currentState() {
    return container.read(authControllerProvider);
  }

  setUp(() {
    repository = FakeAuthRepository();
    storage = FakeSecureStorage();
    logoutRemote = FakeLogoutRemoteDataSource();

    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        secureStorageServiceProvider.overrideWithValue(storage),
        authLogoutRemoteDataSourceProvider.overrideWithValue(logoutRemote),
      ],
    );

    controller = container.read(authControllerProvider.notifier);
  });

  tearDown(() {
    container.dispose();
  });

  group('Controlador de autenticación', () {
    test('Comienza sin sesión iniciada', () {
      expect(currentState().status, AuthStatus.initial);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
    });

    test('Registra correctamente un usuario', () async {
      await controller.register(
        correo: correo,
        nombre: 'Usuario',
        apellido: 'Prueba',
        clave: clave,
        confirmarClave: clave,
      );

      expect(repository.registerCalls, 1);
      expect(currentState().status, AuthStatus.registered);
      expect(currentState().registeredUser?.correo, correo);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test('Rechaza registros con contraseñas diferentes', () async {
      await controller.register(
        correo: correo,
        nombre: 'Usuario',
        apellido: 'Prueba',
        clave: clave,
        confirmarClave: 'otra_clave',
      );

      expect(repository.registerCalls, 0);
      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'VALIDATION_ERROR');
    });

    test('Inicia sesión y guarda correctamente el token', () async {
      await controller.login(correo: correo, clave: clave);

      expect(repository.loginCalls, 1);
      expect(currentState().status, AuthStatus.authenticated);
      expect(currentState().isAuthenticated, isTrue);
      expect(currentState().user?.correo, correo);

      expect(
        container.read(apiSessionTokenProvider),
        '20240000.token_simulado',
      );
    });

    test('Identifica el cambio obligatorio de contraseña', () async {
      repository.debeCambiarClave = true;

      await controller.login(correo: correo, clave: clave);

      expect(currentState().status, AuthStatus.passwordChangeRequired);

      expect(currentState().requiresPasswordChange, isTrue);
      expect(currentState().isAuthenticated, isFalse);
      expect(container.read(apiSessionTokenProvider), isNotNull);

      final localDataSource = container.read(authLocalDataSourceProvider);

      final savedSession = await localDataSource.readSession();

      expect(savedSession?.debeCambiarClave, isTrue);
    });

    test('No consume la API cuando el correo es inválido', () async {
      await controller.login(correo: 'correo-invalido', clave: clave);

      expect(repository.loginCalls, 0);
      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'VALIDATION_ERROR');
    });

    test('Gestiona errores de credenciales incorrectas', () async {
      repository.failure = const ApiException(
        message: 'Correo o contraseña incorrectos.',
        code: 'INVALID_CREDENTIALS',
        statusCode: 401,
      );

      await controller.login(correo: correo, clave: clave);

      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'INVALID_CREDENTIALS');

      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test('Conserva el tiempo de espera de HTTP 429', () async {
      repository.failure = const ApiException(
        message: 'Demasiadas solicitudes.',
        code: 'RATE_LIMIT',
        statusCode: 429,
        retryAfter: 60,
      );

      await controller.login(correo: correo, clave: clave);

      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'RATE_LIMIT');
      expect(currentState().retryAfter, 60);
    });

    test('Evita solicitudes simultáneas de login', () async {
      repository.pendingLogin = Completer<AuthSession>();

      final firstRequest = controller.login(correo: correo, clave: clave);

      expect(currentState().isLoading, isTrue);

      await controller.login(correo: correo, clave: clave);

      expect(repository.loginCalls, 1);

      repository.pendingLogin!.complete(repository.createSession());

      await firstRequest;

      expect(currentState().isAuthenticated, isTrue);
    });

    test('Rechaza sesiones expiradas', () async {
      repository.expiredSession = true;

      await controller.login(correo: correo, clave: clave);

      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'INVALID_SESSION');
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test('Persiste automáticamente la sesión después del login', () async {
      await controller.login(correo: correo, clave: clave);

      final localDataSource = container.read(authLocalDataSourceProvider);

      final savedSession = await localDataSource.readSession();

      expect(savedSession, isNotNull);
      expect(savedSession!.isValid, isTrue);
      expect(savedSession.usuario.correo, correo);

      expect(savedSession.token, container.read(apiSessionTokenProvider));

      expect(currentState().isAuthenticated, isTrue);
    });

    test('Rechaza el login si falla el almacenamiento seguro', () async {
      storage.failWrites = true;

      await controller.login(correo: correo, clave: clave);

      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'SESSION_STORAGE_ERROR');
      expect(currentState().isAuthenticated, isFalse);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test(
      'SEC-001: revoca en el servidor el token que no pudo guardarse',
      () async {
        storage.failWrites = true;

        await controller.login(correo: correo, clave: clave);

        expect(logoutRemote.revokedTokens, ['20240000.token_simulado']);
        expect(currentState().errorCode, 'SESSION_STORAGE_ERROR');
        expect(currentState().message, contains('cerrada en el servidor'));
        expect(currentState().session, isNull);
        expect(container.read(apiSessionTokenProvider), isNull);
        expect(storage.values, isEmpty);
      },
    );

    test(
      'SEC-001: informa cuando la revocación remota no se confirma',
      () async {
        storage.failWrites = true;
        logoutRemote.failure = const ApiException(
          message: 'Servicio no disponible.',
          statusCode: 503,
        );

        await controller.login(correo: correo, clave: clave);

        expect(logoutRemote.revokedTokens, hasLength(1));
        expect(currentState().status, AuthStatus.failure);
        expect(currentState().errorCode, 'SESSION_STORAGE_ERROR');
        expect(currentState().message, contains('ni confirmar su cierre'));
        expect(currentState().isAuthenticated, isFalse);
        expect(currentState().session, isNull);
        expect(container.read(apiSessionTokenProvider), isNull);
      },
    );

    test('No revoca nada cuando el guardado es correcto', () async {
      await controller.login(correo: correo, clave: clave);

      expect(logoutRemote.revokedTokens, isEmpty);
      expect(currentState().isAuthenticated, isTrue);
    });
  });
}
