import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';
import 'package:facturacion_electronica/features/auth/domain/repositories/auth_repository.dart';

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
  late AuthController controller;

  const correo = 'prueba@example.com';
  const clave = 'clave_simulada';

  AuthState currentState() {
    return container.read(authControllerProvider);
  }

  setUp(() {
    repository = FakeAuthRepository();

    container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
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
    });
  });
}
