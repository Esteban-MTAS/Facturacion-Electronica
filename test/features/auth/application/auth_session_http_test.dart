import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

class FakeHttpSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  @override
  Future<void> validateSession({required String token}) async {}
}

class UnauthorizedAdapter implements HttpClientAdapter {
  final started = Completer<void>();

  Completer<void>? pendingResponse;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!started.isCompleted) {
      started.complete();
    }

    if (pendingResponse != null) {
      await pendingResponse!.future;
    }

    return ResponseBody.fromString(
      '{"ok":false,"mensaje":"No autorizado"}',
      401,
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
  const newToken = '20240000.token_nuevo';

  late ProviderContainer container;
  late AuthController controller;
  late UnauthorizedAdapter adapter;
  late Dio dio;

  AuthSession createSession(String sessionToken) {
    return AuthSession(
      token: sessionToken,
      expira: DateTime.now().add(const Duration(hours: 1)),
      debeCambiarClave: false,
      usuario: const AuthUser(
        id: 'usuario-001',
        correo: 'prueba@example.com',
        nombre: 'Usuario',
        apellido: 'Prueba',
        matricula: '20240000',
      ),
    );
  }

  Future<void> activateSession(String sessionToken) async {
    final local = container.read(authLocalDataSourceProvider);

    await local.saveSession(createSession(sessionToken));

    await controller.restoreSession();

    expect(container.read(authControllerProvider).isAuthenticated, isTrue);
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});

    container = ProviderContainer(
      overrides: [
        apiMatriculaProvider.overrideWithValue('20240000'),
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeHttpSessionRemoteDataSource(),
        ),
      ],
    );

    controller = container.read(authControllerProvider.notifier);

    adapter = UnauthorizedAdapter();

    dio = container.read(apiClientProvider);
    dio.httpClientAdapter = adapter;
  });

  tearDown(() {
    container.dispose();
  });

  group('Invalidación global HTTP 401', () {
    test(
      'Invalida la sesión cuando una petición protegida devuelve 401',
      () async {
        await activateSession(token);

        await expectLater(
          dio.get<dynamic>(
            ApiEndpoints.me,
            options: ApiAuth.options(ApiAuthMode.session),
          ),
          throwsA(isA<DioException>()),
        );

        final state = container.read(authControllerProvider);

        expect(state.status, AuthStatus.failure);
        expect(state.errorCode, 'SESSION_EXPIRED');
        expect(state.session, isNull);
        expect(container.read(apiSessionTokenProvider), isNull);

        final local = container.read(authLocalDataSourceProvider);

        expect(await local.readSession(), isNull);
      },
    );

    test(
      'Invalida la sesión cuando el modo alternativo utiliza el token',
      () async {
        await activateSession(token);

        await expectLater(
          dio.get<dynamic>(
            '/catalogos/tasas_itbis',
            options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
          ),
          throwsA(isA<DioException>()),
        );

        expect(
          container.read(authControllerProvider).errorCode,
          'SESSION_EXPIRED',
        );

        expect(container.read(apiSessionTokenProvider), isNull);
      },
    );

    test('Un HTTP 401 con matrícula no invalida la sesión activa', () async {
      await activateSession(token);

      await expectLater(
        dio.post<dynamic>(
          ApiEndpoints.login,
          data: {'correo': 'prueba@example.com', 'clave': 'clave_simulada'},
          options: ApiAuth.options(ApiAuthMode.matricula),
        ),
        throwsA(isA<DioException>()),
      );

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      expect(container.read(apiSessionTokenProvider), token);

      final local = container.read(authLocalDataSourceProvider);

      expect(await local.readSession(), isNotNull);
    });

    test(
      'No invalida una sesión inexistente cuando se utiliza matrícula',
      () async {
        await expectLater(
          dio.get<dynamic>(
            '/catalogos/tasas_itbis',
            options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
          ),
          throwsA(isA<DioException>()),
        );

        expect(
          container.read(authControllerProvider).status,
          AuthStatus.initial,
        );

        expect(container.read(apiSessionTokenProvider), isNull);
      },
    );

    test('Una respuesta 401 tardía no invalida una sesión nueva', () async {
      await activateSession(token);

      adapter.pendingResponse = Completer<void>();

      final request = dio.get<dynamic>(
        ApiEndpoints.me,
        options: ApiAuth.options(ApiAuthMode.session),
      );

      final assertion = expectLater(request, throwsA(isA<DioException>()));

      await adapter.started.future;

      try {
        await controller.invalidateSession(token: token);

        await activateSession(newToken);
      } finally {
        adapter.pendingResponse!.complete();
      }

      await assertion;

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      expect(container.read(apiSessionTokenProvider), newToken);

      final local = container.read(authLocalDataSourceProvider);

      final savedSession = await local.readSession();

      expect(savedSession?.token, newToken);
    });
  });
}
