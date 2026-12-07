import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/config/api_config.dart';
import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

class FakeLogoutStorage implements SecureStorageService {
  final Map<String, String> values = {};

  bool failDeletes = false;

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async {
    return values[key];
  }

  @override
  Future<void> delete({required String key}) async {
    if (failDeletes) {
      throw StateError('Error simulado al eliminar sesión.');
    }

    values.remove(key);
  }
}

class FakeLogoutSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  @override
  Future<void> validateSession({required String token}) async {}
}

class LogoutHttpAdapter implements HttpClientAdapter {
  int calls = 0;
  int statusCode = 200;

  String? lastPath;
  String? lastMethod;
  String? lastAuthorization;

  final started = Completer<void>();

  Completer<void>? pendingResponse;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;

    lastPath = options.path;
    lastMethod = options.method;

    lastAuthorization =
        options.headers[ApiConfig.authorizationHeader] as String?;

    if (!started.isCompleted) {
      started.complete();
    }

    if (pendingResponse != null) {
      await pendingResponse!.future;
    }

    return ResponseBody.fromString(
      statusCode == 200
          ? '{"ok":true,"mensaje":"Sesión cerrada"}'
          : '{"ok":false,"mensaje":"Error simulado"}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const token = '20240000.token_simulado';

  late ProviderContainer container;
  late AuthController controller;
  late FakeLogoutStorage storage;
  late LogoutHttpAdapter adapter;

  AuthState currentState() {
    return container.read(authControllerProvider);
  }

  Future<void> activateSession() async {
    final local = container.read(authLocalDataSourceProvider);

    await local.saveSession(
      AuthSession(
        token: token,
        expira: DateTime.now().add(const Duration(hours: 1)),
        debeCambiarClave: false,
        usuario: const AuthUser(
          id: 'usuario-001',
          correo: 'prueba@example.com',
          nombre: 'Usuario',
          apellido: 'Prueba',
          matricula: '20240000',
        ),
      ),
    );

    await controller.restoreSession();

    expect(currentState().isAuthenticated, isTrue);
  }

  setUp(() {
    storage = FakeLogoutStorage();

    container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        apiMatriculaProvider.overrideWithValue('20240000'),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeLogoutSessionRemoteDataSource(),
        ),
      ],
    );

    controller = container.read(authControllerProvider.notifier);

    adapter = LogoutHttpAdapter();

    container.read(apiClientProvider).httpClientAdapter = adapter;
  });

  tearDown(() {
    container.dispose();
  });

  group('Cierre de sesión', () {
    test('Cierra correctamente la sesión local y remota', () async {
      await activateSession();

      await controller.logout();

      expect(adapter.calls, 1);
      expect(adapter.lastPath, ApiEndpoints.logout);
      expect(adapter.lastMethod, 'POST');
      expect(adapter.lastAuthorization, token);

      expect(currentState().status, AuthStatus.initial);
      expect(currentState().isAuthenticated, isFalse);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);

      await controller.restoreSession();

      expect(currentState().session, isNull);
      expect(currentState().isAuthenticated, isFalse);
    });

    test('Completa el logout local cuando el servidor devuelve 401', () async {
      await activateSession();

      adapter.statusCode = 401;

      await controller.logout();

      expect(adapter.calls, 1);
      expect(currentState().status, AuthStatus.initial);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test(
      'Cierra la sesión local cuando el servidor no está disponible',
      () async {
        await activateSession();

        adapter.statusCode = 503;

        await controller.logout();

        expect(adapter.calls, 1);
        expect(currentState().status, AuthStatus.failure);
        expect(currentState().errorCode, 'LOGOUT_REMOTE_ERROR');
        expect(currentState().isAuthenticated, isFalse);
        expect(currentState().session, isNull);
        expect(container.read(apiSessionTokenProvider), isNull);
        expect(storage.values, isEmpty);
      },
    );

    test('No consume la API cuando no hay token activo', () async {
      await controller.logout();

      expect(adapter.calls, 0);
      expect(currentState().status, AuthStatus.initial);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });

    test('Intenta el logout remoto si falla la eliminación local', () async {
      await activateSession();

      storage.failDeletes = true;

      await controller.logout();

      expect(adapter.calls, 1);
      expect(currentState().status, AuthStatus.failure);
      expect(currentState().errorCode, 'SESSION_STORAGE_ERROR');
      expect(currentState().isAuthenticated, isFalse);
      expect(currentState().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);

      expect(storage.values, isNotEmpty);
    });

    test('Evita solicitudes simultáneas de cierre de sesión', () async {
      await activateSession();

      adapter.pendingResponse = Completer<void>();

      final firstRequest = controller.logout();

      await adapter.started.future;

      try {
        expect(currentState().isLoading, isTrue);
        expect(currentState().isAuthenticated, isFalse);

        await controller.logout();

        expect(adapter.calls, 1);
      } finally {
        adapter.pendingResponse!.complete();
      }

      await firstRequest;

      expect(currentState().status, AuthStatus.initial);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });
  });
}
