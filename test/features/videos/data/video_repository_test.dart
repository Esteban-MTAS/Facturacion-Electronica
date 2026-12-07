import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/videos/data/datasources/video_remote_data_source.dart';
import 'package:facturacion_electronica/features/videos/data/repositories/video_repository_impl.dart';

/// Adaptador HTTP simulado: no se realiza ninguna llamada real.
class _VideoHttpAdapter implements HttpClientAdapter {
  int requests = 0;
  RequestOptions? lastRequest;

  int statusCode = 200;
  Object? body = {
    'ok': true,
    'videos': [
      {
        'id': 'v1',
        'nombre': 'Video simulado',
        'codigo_youtube': 'oPc71x6FSCE',
        'url': 'https://www.youtube.com/watch?v=oPc71x6FSCE',
        'embed': 'https://www.youtube.com/embed/oPc71x6FSCE',
        'miniatura': 'https://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg',
      },
    ],
  };
  Map<String, List<String>> headers = {
    'content-type': ['application/json'],
  };
  DioExceptionType? failWith;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    lastRequest = options;

    final failure = failWith;
    if (failure != null) {
      throw DioException(requestOptions: options, type: failure);
    }

    return ResponseBody.fromString(
      body is String ? body as String : jsonEncode(body),
      statusCode,
      headers: headers,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Dio dio;
  late _VideoHttpAdapter adapter;
  late VideoRepositoryImpl repository;

  setUp(() {
    adapter = _VideoHttpAdapter();
    dio = ApiClient.create(
      getMatricula: () => '20240000',
      getToken: () => '20240000.token_simulado',
    )..httpClientAdapter = adapter;
    repository = VideoRepositoryImpl(VideoRemoteDataSource(dio));
  });

  tearDown(() => dio.close(force: true));

  TypeMatcher<ApiException> apiException({String? code, int? statusCode}) {
    var matcher = isA<ApiException>();
    if (code != null) matcher = matcher.having((e) => e.code, 'code', code);
    if (statusCode != null) {
      matcher = matcher.having((e) => e.statusCode, 'statusCode', statusCode);
    }
    return matcher;
  }

  test('GET /videos con autenticación por matrícula', () async {
    final videos = await repository.fetchVideos();

    expect(videos.single.codigoYoutube, 'oPc71x6FSCE');
    expect(adapter.requests, 1);

    final request = adapter.lastRequest!;
    expect(request.method, 'GET');
    expect(request.uri.toString(), 'https://factura.ia3x.com/apix/videos');
    // El contrato exige matrícula, aunque haya una sesión abierta.
    expect(request.headers['Authorization'], '20240000');
  });

  test('catálogo vacío', () async {
    adapter.body = {'ok': true, 'videos': []};

    expect(await repository.fetchVideos(), isEmpty);
  });

  test('respuesta inválida → INVALID_RESPONSE', () async {
    adapter.body = {'ok': true, 'items': []};

    await expectLater(
      repository.fetchVideos(),
      throwsA(apiException(code: 'INVALID_RESPONSE', statusCode: 200)),
    );
  });

  test('cuerpo que no es JSON → INVALID_RESPONSE', () async {
    adapter.body = '<html>error</html>';
    adapter.headers = {
      'content-type': ['text/html'],
    };

    await expectLater(
      repository.fetchVideos(),
      throwsA(apiException(code: 'INVALID_RESPONSE')),
    );
  });

  test('error de conexión → mensaje de conectividad', () async {
    adapter.failWith = DioExceptionType.connectionError;

    await expectLater(
      repository.fetchVideos(),
      throwsA(
        apiException().having(
          (e) => e.message,
          'message',
          'No se pudo establecer conexión.',
        ),
      ),
    );
  });

  test('tiempo de espera agotado', () async {
    adapter.failWith = DioExceptionType.receiveTimeout;

    await expectLater(
      repository.fetchVideos(),
      throwsA(
        apiException().having(
          (e) => e.message,
          'message',
          'Se agotó el tiempo de espera.',
        ),
      ),
    );
  });

  test('usa el mensaje `error` de la API', () async {
    adapter
      ..statusCode = 401
      ..body = {
        'ok': false,
        'error': 'Matrícula no registrada',
        'codigo': 'NO_AUTORIZADO',
      };

    await expectLater(
      repository.fetchVideos(),
      throwsA(
        apiException(
          code: 'NO_AUTORIZADO',
          statusCode: 401,
        ).having((e) => e.message, 'message', 'Matrícula no registrada'),
      ),
    );
  });

  test('HTTP 429: respeta Retry-After y no vuelve a llamar a la API', () async {
    adapter
      ..statusCode = 429
      ..body = {'ok': false, 'codigo': 'RATE_LIMIT', 'reintentar_en': 30}
      ..headers = {
        'content-type': ['application/json'],
        'retry-after': ['30'],
      };

    await expectLater(
      repository.fetchVideos(),
      throwsA(
        apiException(statusCode: 429)
            .having((e) => e.retryAfter, 'retryAfter', 30),
      ),
    );

    // Reintento inmediato: el cliente lo bloquea sin enviar la solicitud.
    await expectLater(
      repository.fetchVideos(),
      throwsA(apiException(code: 'RATE_LIMIT', statusCode: 429)),
    );
    expect(adapter.requests, 1);
  });
}
