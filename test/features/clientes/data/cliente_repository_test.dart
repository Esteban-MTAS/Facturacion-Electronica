import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/clientes/data/datasources/cliente_remote_data_source.dart';
import 'package:facturacion_electronica/features/clientes/data/repositories/cliente_repository_impl.dart';

/// Adaptador HTTP simulado: no se realiza ninguna llamada real.
class _Adapter implements HttpClientAdapter {
  int requests = 0;
  RequestOptions? last;
  int statusCode = 200;
  Object? body = {'ok': true, 'clientes': <Object>[]};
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
    last = options;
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

const _cliente = {
  'id': '9',
  'rnc': '131880681',
  'nombre': 'EMPRESA EJEMPLO SRL',
  'correo': 'compras@ejemplo.com',
};

void main() {
  late Dio dio;
  late _Adapter adapter;
  late ClienteRepositoryImpl repository;

  setUp(() {
    adapter = _Adapter();
    dio = ApiClient.create(
      getMatricula: () => '20240000',
      getToken: () => '20240000.token_simulado',
    )..httpClientAdapter = adapter;
    repository = ClienteRepositoryImpl(ClienteRemoteDataSource(dio));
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

  group('GET /clientes', () {
    test('usa el token de sesión, pide 100 por página y lista', () async {
      adapter.body = {
        'ok': true,
        'clientes': [_cliente],
      };

      final lista = await repository.obtenerClientes();

      expect(lista.single.nombre, 'EMPRESA EJEMPLO SRL');
      final request = adapter.last!;
      expect(request.method, 'GET');
      expect(request.uri.path, '/apix/clientes');
      expect(request.uri.queryParameters['por_pagina'], '100');
      expect(request.uri.queryParameters.containsKey('q'), isFalse);
      expect(request.headers['Authorization'], '20240000.token_simulado');
    });

    test('envía la búsqueda en q', () async {
      await repository.obtenerClientes(busqueda: '  ejemplo ');

      expect(adapter.last!.uri.queryParameters['q'], 'ejemplo');
    });

    test('lista vacía', () async {
      expect(await repository.obtenerClientes(), isEmpty);
    });

    test('sin clave clientes → INVALID_RESPONSE', () async {
      adapter.body = {'ok': true};

      await expectLater(
        repository.obtenerClientes(),
        throwsA(apiException(code: 'INVALID_RESPONSE', statusCode: 200)),
      );
    });

    test('cliente sin id → INVALID_RESPONSE (no TypeError)', () async {
      adapter.body = {
        'ok': true,
        'clientes': [
          {'nombre': 'Sin id'},
        ],
      };

      await expectLater(
        repository.obtenerClientes(),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });

    test('ok:false en un 200 → error genérico del cliente HTTP', () async {
      adapter.body = {'ok': false, 'clientes': <Object>[]};

      await expectLater(
        repository.obtenerClientes(),
        throwsA(
          apiException().having(
            (e) => e.message,
            'message',
            'No se pudo completar la solicitud.',
          ),
        ),
      );
    });

    test('401 usa el mensaje de la API', () async {
      adapter
        ..statusCode = 401
        ..body = {'ok': false, 'error': 'Sesión inválida', 'codigo': 'X'};

      await expectLater(
        repository.obtenerClientes(),
        throwsA(
          apiException(statusCode: 401)
              .having((e) => e.message, 'message', 'Sesión inválida'),
        ),
      );
    });

    test('429: respeta Retry-After y no reintenta', () async {
      adapter
        ..statusCode = 429
        ..body = {'ok': false, 'codigo': 'RATE_LIMIT', 'reintentar_en': 20}
        ..headers = {
          'content-type': ['application/json'],
          'retry-after': ['20'],
        };

      await expectLater(
        repository.obtenerClientes(),
        throwsA(
          apiException(statusCode: 429)
              .having((e) => e.retryAfter, 'retryAfter', 20),
        ),
      );
      await expectLater(
        repository.obtenerClientes(),
        throwsA(apiException(statusCode: 429)),
      );
      expect(adapter.requests, 1);
    });

    test('error de conexión', () async {
      adapter.failWith = DioExceptionType.connectionError;

      await expectLater(
        repository.obtenerClientes(),
        throwsA(
          apiException().having(
            (e) => e.message,
            'message',
            'No se pudo establecer conexión.',
          ),
        ),
      );
    });
  });

  group('POST /clientes', () {
    test('crea con rnc en el cuerpo y devuelve el cliente', () async {
      adapter
        ..statusCode = 201
        ..body = {'ok': true, 'mensaje': 'Creado', 'cliente': _cliente};

      final cliente = await repository.crearCliente(
        nombre: 'EMPRESA EJEMPLO SRL',
        rncCedula: '131880681',
      );

      expect(cliente.id, '9');
      final request = adapter.last!;
      expect(request.method, 'POST');
      expect(request.uri.path, '/apix/clientes');
      expect(request.data, {
        'nombre': 'EMPRESA EJEMPLO SRL',
        'rnc': '131880681',
      });
      expect(request.headers['Authorization'], '20240000.token_simulado');
    });

    test('409 duplicado muestra el mensaje de la API', () async {
      adapter
        ..statusCode = 409
        ..body = {'ok': false, 'error': 'El RNC ya existe', 'codigo': 'DUP'};

      await expectLater(
        repository.crearCliente(nombre: 'X', rncCedula: '131880681'),
        throwsA(
          apiException(statusCode: 409)
              .having((e) => e.message, 'message', 'El RNC ya existe'),
        ),
      );
    });

    test('422 de validación', () async {
      adapter
        ..statusCode = 422
        ..body = {'ok': false, 'error': 'RNC inválido', 'codigo': 'VALIDACION'};

      await expectLater(
        repository.crearCliente(nombre: 'X', rncCedula: '123'),
        throwsA(apiException(statusCode: 422)),
      );
    });

    test('201 sin cliente → INVALID_RESPONSE', () async {
      adapter
        ..statusCode = 201
        ..body = {'ok': true};

      await expectLater(
        repository.crearCliente(nombre: 'X', rncCedula: ''),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });
  });

  group('PUT /clientes/{id}', () {
    test('actualiza con el cliente devuelto por la API', () async {
      adapter.body = {'ok': true, 'cliente': _cliente};

      final cliente = await repository.actualizarCliente(
        id: '9',
        nombre: 'EMPRESA EJEMPLO SRL',
        rncCedula: '131880681',
      );

      expect(cliente.id, '9');
      expect(adapter.last!.method, 'PUT');
      expect(adapter.last!.uri.path, '/apix/clientes/9');
    });

    test('si la API no devuelve el cliente, usa lo enviado', () async {
      adapter.body = {'ok': true, 'mensaje': 'Actualizado'};

      final cliente = await repository.actualizarCliente(
        id: '9',
        nombre: ' Nuevo nombre ',
        rncCedula: '',
        telefono: '809-555-0000',
      );

      expect(cliente.id, '9');
      expect(cliente.nombre, 'Nuevo nombre');
      expect(cliente.telefono, '809-555-0000');
    });

    test('404 no encontrado', () async {
      adapter
        ..statusCode = 404
        ..body = {'ok': false, 'error': 'No encontrado', 'codigo': 'NF'};

      await expectLater(
        repository.actualizarCliente(id: '1', nombre: 'X', rncCedula: ''),
        throwsA(apiException(statusCode: 404)),
      );
    });
  });

  group('DELETE /clientes/{id}', () {
    test('elimina', () async {
      adapter.body = {'ok': true, 'mensaje': 'Eliminado'};

      await repository.eliminarCliente('9');

      expect(adapter.last!.method, 'DELETE');
      expect(adapter.last!.uri.path, '/apix/clientes/9');
    });

    test('404 no encontrado', () async {
      adapter
        ..statusCode = 404
        ..body = {'ok': false, 'error': 'No encontrado', 'codigo': 'NF'};

      await expectLater(
        repository.eliminarCliente('9'),
        throwsA(apiException(statusCode: 404)),
      );
    });
  });

  group('GET /rnc/{rnc}', () {
    test('consulta con autenticación por matrícula', () async {
      adapter.body = {
        'ok': true,
        'contribuyente': {
          'rnc': '131880681',
          'nombre': 'EMPRESA EJEMPLO SRL',
          'estado': 'ACTIVO',
        },
      };

      final c = await repository.consultarRnc(' 131880681 ');

      expect(c.nombre, 'EMPRESA EJEMPLO SRL');
      final request = adapter.last!;
      expect(request.method, 'GET');
      expect(request.uri.path, '/apix/rnc/131880681');
      // El contrato exige matrícula, no token de sesión.
      expect(request.headers['Authorization'], '20240000');
    });

    test('404: RNC no encontrado', () async {
      adapter
        ..statusCode = 404
        ..body = {'ok': false, 'error': 'No encontrado', 'codigo': 'NF'};

      await expectLater(
        repository.consultarRnc('131880681'),
        throwsA(apiException(statusCode: 404)),
      );
    });

    test('sin contribuyente → INVALID_RESPONSE', () async {
      adapter.body = {'ok': true};

      await expectLater(
        repository.consultarRnc('131880681'),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });

    test('contribuyente sin nombre → INVALID_RESPONSE', () async {
      adapter.body = {
        'ok': true,
        'contribuyente': {'rnc': '131880681'},
      };

      await expectLater(
        repository.consultarRnc('131880681'),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });

    test('429: no reintenta', () async {
      adapter
        ..statusCode = 429
        ..body = {'ok': false, 'codigo': 'RATE_LIMIT', 'reintentar_en': 10}
        ..headers = {
          'content-type': ['application/json'],
          'retry-after': ['10'],
        };

      await expectLater(
        repository.consultarRnc('131880681'),
        throwsA(apiException(statusCode: 429)),
      );
      await expectLater(
        repository.consultarRnc('131880681'),
        throwsA(apiException(statusCode: 429)),
      );
      expect(adapter.requests, 1);
    });
  });
}
