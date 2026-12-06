import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';

class FakeHttpAdapter implements HttpClientAdapter {
  int requestCount = 0;

  RequestOptions? lastRequest;

  int statusCode = 200;

  Map<String, dynamic> responseData = {'ok': true};

  Map<String, List<String>> responseHeaders = {
    'content-type': ['application/json'],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    lastRequest = options;

    return ResponseBody.fromString(
      jsonEncode(responseData),
      statusCode,
      headers: responseHeaders,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Dio dio;
  late FakeHttpAdapter adapter;

  String? token;

  const matricula = '20240000';
  const testToken = '20240000.token_simulado';

  setUp(() {
    token = null;

    adapter = FakeHttpAdapter();

    dio = ApiClient.create(
      getMatricula: () => matricula,
      getToken: () => token,
    );

    dio.httpClientAdapter = adapter;
  });

  tearDown(() {
    dio.close(force: true);
  });

  Matcher apiFailure(Matcher matcher) {
    return isA<DioException>().having(
      (error) => error.error,
      'ApiException',
      matcher,
    );
  }

  group('Autenticación HTTP', () {
    test('Utiliza matrícula antes de iniciar sesión', () async {
      await dio.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matricula),
      );

      expect(adapter.lastRequest!.headers['Authorization'], matricula);
    });

    test('Utiliza token de sesión sin Bearer', () async {
      token = testToken;

      await dio.get('/auth/me', options: ApiAuth.options(ApiAuthMode.session));

      expect(adapter.lastRequest!.headers['Authorization'], testToken);
    });

    test('Rechaza sesión cuando no existe token', () async {
      await expectLater(
        dio.get('/auth/me', options: ApiAuth.options(ApiAuthMode.session)),
        throwsA(isA<DioException>()),
      );

      expect(adapter.requestCount, 0);
    });

    test('Utiliza matrícula si no existe sesión', () async {
      await dio.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(adapter.lastRequest!.headers['Authorization'], matricula);
    });

    test('Prioriza token cuando existe sesión', () async {
      token = testToken;

      await dio.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(adapter.lastRequest!.headers['Authorization'], testToken);
    });

    test('No envía credenciales a rutas públicas', () async {
      token = testToken;

      await dio.get(
        '/empresa/logo-por-defecto',
        options: ApiAuth.options(ApiAuthMode.none),
      );

      expect(
        adapter.lastRequest!.headers.keys.any(
          (key) => key.toLowerCase() == 'authorization',
        ),
        isFalse,
      );
    });

    test('Bloquea solicitudes a dominios externos', () async {
      token = testToken;

      await expectLater(
        dio.get(
          'https://example.com',
          options: ApiAuth.options(ApiAuthMode.session),
        ),
        throwsA(isA<DioException>()),
      );

      expect(adapter.requestCount, 0);
    });
  });

  group('Manejo de errores HTTP', () {
    test('Identifica una sesión inválida con HTTP 401', () async {
      token = testToken;

      adapter.statusCode = 401;
      adapter.responseData = {'ok': false, 'error': 'Sesión inválida'};

      await expectLater(
        dio.get('/auth/me', options: ApiAuth.options(ApiAuthMode.session)),
        throwsA(
          apiFailure(
            isA<ApiException>()
                .having((error) => error.statusCode, 'statusCode', 401)
                .having(
                  (error) => error.sessionInvalid,
                  'sessionInvalid',
                  true,
                ),
          ),
        ),
      );
    });

    test('Un login incorrecto no invalida la sesión', () async {
      adapter.statusCode = 401;

      adapter.responseData = {'ok': false, 'error': 'Credenciales incorrectas'};

      await expectLater(
        dio.post(
          '/auth/login',
          options: ApiAuth.options(ApiAuthMode.matricula),
        ),
        throwsA(
          apiFailure(
            isA<ApiException>().having(
              (error) => error.sessionInvalid,
              'sessionInvalid',
              false,
            ),
          ),
        ),
      );
    });

    test('Procesa correctamente HTTP 422', () async {
      adapter.statusCode = 422;

      adapter.responseData = {
        'ok': false,
        'error': 'Datos inválidos',
        'codigo': 'VALIDACION',
      };

      await expectLater(
        dio.post(
          '/facturas/calcular',
          options: ApiAuth.options(ApiAuthMode.matricula),
        ),
        throwsA(
          apiFailure(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              422,
            ),
          ),
        ),
      );
    });

    test('Detecta errores JSON con HTTP 200', () async {
      adapter.responseData = {'ok': false, 'error': 'Operación fallida'};

      await expectLater(
        dio.get('/catalogos', options: ApiAuth.options(ApiAuthMode.matricula)),
        throwsA(
          apiFailure(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              'Operación fallida',
            ),
          ),
        ),
      );
    });

    test('Respeta HTTP 429 y evita nuevas solicitudes', () async {
      adapter.statusCode = 429;

      adapter.responseData = {
        'ok': false,
        'codigo': 'RATE_LIMIT',
        'error': 'Demasiadas solicitudes',
        'reintentar_en': 30,
      };

      adapter.responseHeaders['retry-after'] = ['45'];

      await expectLater(
        dio.get('/catalogos', options: ApiAuth.options(ApiAuthMode.matricula)),
        throwsA(
          apiFailure(
            isA<ApiException>().having(
              (error) => error.retryAfter,
              'retryAfter',
              45,
            ),
          ),
        ),
      );

      await expectLater(
        dio.get('/catalogos', options: ApiAuth.options(ApiAuthMode.matricula)),
        throwsA(
          apiFailure(
            isA<ApiException>().having(
              (error) => error.isRateLimited,
              'isRateLimited',
              true,
            ),
          ),
        ),
      );

      expect(adapter.requestCount, 1);
    });
  });

  group('Integración con Riverpod', () {
    test('Comparte el cliente y actualiza la autenticación', () async {
      final container = ProviderContainer(
        overrides: [apiMatriculaProvider.overrideWithValue('20240000')],
      );

      addTearDown(container.dispose);

      final client = container.read(apiClientProvider);

      final fakeAdapter = FakeHttpAdapter();

      client.httpClientAdapter = fakeAdapter;

      expect(container.read(apiClientProvider), same(client));

      await client.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(fakeAdapter.lastRequest!.headers['Authorization'], '20240000');

      container
          .read(apiSessionTokenProvider.notifier)
          .setToken('20240000.token_simulado');

      await client.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(
        fakeAdapter.lastRequest!.headers['Authorization'],
        '20240000.token_simulado',
      );

      container.read(apiSessionTokenProvider.notifier).clear();

      await client.get(
        '/catalogos',
        options: ApiAuth.options(ApiAuthMode.matriculaOrSession),
      );

      expect(fakeAdapter.lastRequest!.headers['Authorization'], '20240000');

      expect(container.read(apiClientProvider), same(client));
    });
  });

  group('Seguridad de registros HTTP', () {
    test('No registra credenciales ni datos sensibles', () async {
      final logs = <String>[];

      final client = ApiClient.create(
        getMatricula: () => '20240000',
        getToken: () => '20240000.token_secreto',
        log: logs.add,
      );

      addTearDown(() => client.close(force: true));

      final fakeAdapter = FakeHttpAdapter();

      client.httpClientAdapter = fakeAdapter;

      await client.post(
        '/facturas/id_privado',
        data: {'clave': 'password_secreto', 'rnc': '131880681'},
        options: ApiAuth.options(ApiAuthMode.session),
      );

      fakeAdapter.statusCode = 401;

      fakeAdapter.responseData = {'ok': false, 'error': 'mensaje_sensible'};

      await expectLater(
        client.get('/auth/me', options: ApiAuth.options(ApiAuthMode.session)),
        throwsA(isA<DioException>()),
      );

      expect(logs, [
        '[HTTP] Solicitud: POST',
        '[HTTP] Respuesta: POST 200',
        '[HTTP] Solicitud: GET',
        '[HTTP] Error: GET 401',
      ]);

      final output = logs.join('\n');

      expect(output, isNot(contains('20240000')));
      expect(output, isNot(contains('token_secreto')));
      expect(output, isNot(contains('password_secreto')));
      expect(output, isNot(contains('131880681')));
      expect(output, isNot(contains('id_privado')));
      expect(output, isNot(contains('mensaje_sensible')));
    });
  });
}
