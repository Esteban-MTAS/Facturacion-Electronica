import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';

import '../../support/auth_test_doubles.dart';

void main() {
  late ProviderContainer container;
  late ControllableSecureStorage storage;
  late RecordingAdapter adapter;
  late Dio dio;

  setUp(() {
    storage = ControllableSecureStorage();
    adapter = RecordingAdapter();

    container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        apiMatriculaProvider.overrideWithValue('20240000'),
      ],
    );

    dio = container.read(apiClientProvider);
    dio.httpClientAdapter = adapter;
    adapter.readGlobalToken = () => container.read(apiSessionTokenProvider);
  });

  tearDown(() {
    container.dispose();
  });

  group('Autorización explícita (SEC-003)', () {
    test('Usa el token explícito y lo retira de extra', () async {
      final options = ApiAuth.explicitSession(fakeToken);

      await dio.get<dynamic>(ApiEndpoints.me, options: options);

      final request = adapter.requests.single;

      expect(request.authorization, fakeToken);
      expect(request.explicitTokenInExtra, isFalse);
      expect(request.explicitSession, isTrue);
      expect(request.globalTokenAtSend, isNull);
    });

    test('El token explícito tiene prioridad sobre el token global', () async {
      container.read(apiSessionTokenProvider.notifier).setToken(fakeOldToken);

      await dio.get<dynamic>(
        ApiEndpoints.me,
        options: ApiAuth.explicitSession(fakeToken),
      );

      expect(adapter.requests.single.authorization, fakeToken);
    });

    test('Rechaza un token explícito fuera del modo sesión', () async {
      final options = Options(
        extra: {
          ApiAuth.modeKey: ApiAuthMode.matricula,
          ApiAuth.explicitTokenKey: fakeToken,
        },
      );

      await expectLater(
        dio.get<dynamic>('/catalogos/tasas_itbis', options: options),
        throwsA(isA<DioException>()),
      );

      expect(adapter.requests, isEmpty);
    });

    test('Conserva el bloqueo de destinos externos', () async {
      await expectLater(
        dio.get<dynamic>(
          'https://externo.example.com/auth/me',
          options: ApiAuth.explicitSession(fakeToken),
        ),
        throwsA(isA<DioException>()),
      );

      expect(adapter.requests, isEmpty);
    });

    test('Un 401 explícito no invalida la sesión global activa', () async {
      await container
          .read(authLocalDataSourceProvider)
          .saveSession(fakeSession(token: fakeOldToken));

      await container.read(authControllerProvider.notifier).restoreSession();

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      adapter.statusByPath[ApiEndpoints.me] = 401;

      await expectLater(
        dio.get<dynamic>(
          ApiEndpoints.me,
          options: ApiAuth.explicitSession(fakeToken),
        ),
        throwsA(isA<DioException>()),
      );

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      expect(container.read(apiSessionTokenProvider), fakeOldToken);
    });

    test('Respeta el bloqueo compartido por HTTP 429', () async {
      adapter.statusByPath['/catalogos/tasas_itbis'] = 429;
      adapter.retryAfter = 30;

      await expectLater(
        dio.get<dynamic>(
          '/catalogos/tasas_itbis',
          options: ApiAuth.options(ApiAuthMode.matricula),
        ),
        throwsA(isA<DioException>()),
      );

      final calls = adapter.requests.length;

      try {
        await dio.get<dynamic>(
          ApiEndpoints.me,
          options: ApiAuth.explicitSession(fakeToken),
        );
        fail('La solicitud debía bloquearse por HTTP 429.');
      } on DioException catch (error) {
        final failure = error.error;

        expect(failure, isA<ApiException>());
        expect((failure as ApiException).code, 'RATE_LIMIT');
      }

      expect(adapter.requests.length, calls);
    });
  });
}
