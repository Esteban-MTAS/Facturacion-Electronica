import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import '../../../support/app_test_harness.dart';
import '../../../support/auth_test_doubles.dart';

void main() {
  late ControllableSecureStorage storage;
  late FakeSessionRemoteDataSource remote;
  late FakeAuthRepository repository;
  late ProviderContainer container;

  setUp(() {
    storage = ControllableSecureStorage();
    remote = FakeSessionRemoteDataSource();
    repository = FakeAuthRepository();

    container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        authSessionRemoteDataSourceProvider.overrideWithValue(remote),
        authRepositoryProvider.overrideWithValue(repository),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  AuthController controller() =>
      container.read(authControllerProvider.notifier);
  AuthState state() => container.read(authControllerProvider);

  group('Reintento de la restauración', () {
    test('Un error temporal conserva la sesión y permite reintentar', () async {
      await container
          .read(authLocalDataSourceProvider)
          .saveSession(fakeSession());
      remote.failure = const ApiException(
        message: 'No se pudo establecer conexión.',
      );

      await controller().restoreSession();

      expect(state().canRetryRestore, isTrue);
      expect(state().session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isNotEmpty);

      remote.failure = null;
      await controller().restoreSession();

      expect(state().isAuthenticated, isTrue);
      expect(state().canRetryRestore, isFalse);

      await controller().invalidateSession(token: fakeToken);
    });

    test('Un fallo de lectura del almacenamiento permite reintentar', () async {
      storage.failAllReads = true;

      await controller().restoreSession();

      expect(state().errorCode, 'SESSION_STORAGE_ERROR');
      expect(state().canRetryRestore, isTrue);
    });

    test('Una sesión rechazada (401) no ofrece reintentar', () async {
      await container
          .read(authLocalDataSourceProvider)
          .saveSession(fakeSession());
      remote.failure = const ApiException(
        message: 'Autenticación no válida.',
        statusCode: 401,
        sessionInvalid: true,
      );

      await controller().restoreSession();

      expect(state().errorCode, 'SESSION_EXPIRED');
      expect(state().canRetryRestore, isFalse);
      expect(storage.values, isEmpty);
    });

    test(
      'Los errores de login no ofrecen reintentar la restauración',
      () async {
        repository.loginFailure = const ApiException(
          message: 'No se pudo establecer conexión.',
        );

        await controller().login(correo: 'prueba@example.com', clave: 'clave');

        expect(state().hasError, isTrue);
        expect(state().canRetryRestore, isFalse);
      },
    );
  });

  group('Protección de rutas con reintento pendiente', () {
    const guard = AuthRouteGuard();
    const retry = AuthState(
      status: AuthStatus.failure,
      message: 'No se pudo establecer conexión.',
      canRetryRestore: true,
    );

    test('Permanece en la pantalla de carga', () {
      expect(
        guard.redirect(
          authState: retry,
          restoring: false,
          location: AuthRoutes.home,
        ),
        AuthRoutes.splash,
      );
      expect(
        guard.redirect(
          authState: retry,
          restoring: false,
          location: AuthRoutes.login,
        ),
        AuthRoutes.splash,
      );
      expect(
        guard.redirect(
          authState: retry,
          restoring: false,
          location: AuthRoutes.splash,
        ),
        isNull,
      );
    });
  });

  group('Refresco del router', () {
    test('No refresca con cambios que no afectan al acceso', () async {
      final refresh = container.read(authRouterRefreshProvider);

      var notifications = 0;
      refresh.addListener(() => notifications++);

      await controller().register(
        correo: 'prueba@example.com',
        nombre: 'Usuario',
        apellido: 'Prueba',
        clave: 'clave_simulada',
        confirmarClave: 'clave_simulada',
      );
      controller().clearFeedback();

      repository.loginFailure = const ApiException(message: 'Error simulado.');
      await controller().login(correo: 'prueba@example.com', clave: 'clave');

      expect(notifications, 0);

      repository.loginFailure = null;
      await controller().login(correo: 'prueba@example.com', clave: 'clave');

      expect(notifications, 1);

      await controller().invalidateSession(token: fakeToken);

      expect(notifications, 2);
    });
  });

  group('Configuración de la API', () {
    test('Sin matrícula informa API_NOT_CONFIGURED sin enviar nada', () async {
      final adapter = RecordingAdapter();
      final dio = ApiClient.create(getMatricula: () => '', getToken: () => null)
        ..httpClientAdapter = adapter;

      try {
        await dio.post<dynamic>(
          '/auth/login',
          options: ApiAuth.options(ApiAuthMode.matricula),
        );
        fail('La solicitud debía rechazarse.');
      } on DioException catch (error) {
        final failure = error.error;

        expect(failure, isA<ApiException>());
        expect((failure as ApiException).code, 'API_NOT_CONFIGURED');
      }

      expect(adapter.requests, isEmpty);
    });

    test('Con token de sesión no exige la matrícula', () async {
      final adapter = RecordingAdapter();
      final dio = ApiClient.create(
        getMatricula: () => '',
        getToken: () => fakeToken,
      )..httpClientAdapter = adapter;

      await dio.get<dynamic>(
        '/catalogos/tasas_itbis',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(adapter.requests.single.authorization, fakeToken);
    });
  });
}
