import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:facturacion_electronica/features/auth/data/repositories/auth_repository_impl.dart';

class AuthFakeAdapter implements HttpClientAdapter {
  int statusCode = 200;

  Map<String, dynamic> responseData = {};

  RequestOptions? lastRequest;

  Map<String, List<String>> responseHeaders = {
    'content-type': ['application/json'],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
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
  late AuthFakeAdapter adapter;
  late AuthRepositoryImpl repository;

  const matricula = '20240000';
  const correo = 'prueba@example.com';
  const clave = 'clave_simulada';

  final userJson = <String, dynamic>{
    'id': 'usuario-001',
    'correo': correo,
    'nombre': 'Usuario',
    'apellido': 'Prueba',
    'matricula': matricula,
    'creado': '2026-12-05T10:00:00Z',
    'ultimo_login': null,
    'foto_url': null,
  };

  Map<String, dynamic> loginResponse({DateTime? expiration}) {
    return {
      'ok': true,
      'mensaje': 'Sesión iniciada',
      'token': '20240000.token_simulado',
      'expira': (expiration ?? DateTime.now().add(const Duration(hours: 1)))
          .toIso8601String(),
      'debe_cambiar_clave': false,
      'usuario': userJson,
    };
  }

  setUp(() {
    adapter = AuthFakeAdapter();

    dio = ApiClient.create(getMatricula: () => matricula, getToken: () => null);

    dio.httpClientAdapter = adapter;

    repository = AuthRepositoryImpl(AuthRemoteDataSource(dio));
  });

  tearDown(() {
    dio.close(force: true);
  });

  group('Repositorio de autenticación', () {
    test('Registra correctamente un usuario', () async {
      adapter.statusCode = 201;

      adapter.responseData = {
        'ok': true,
        'mensaje': 'Usuario creado',
        'usuario': userJson,
      };

      final user = await repository.register(
        correo: correo,
        nombre: 'Usuario',
        apellido: 'Prueba',
        clave: clave,
      );

      expect(user.id, 'usuario-001');
      expect(user.correo, correo);
      expect(user.nombreCompleto, 'Usuario Prueba');

      expect(adapter.lastRequest!.method, 'POST');
      expect(adapter.lastRequest!.path, '/usuarios');

      expect(adapter.lastRequest!.headers['Authorization'], matricula);

      expect(adapter.lastRequest!.data, {
        'correo': correo,
        'nombre': 'Usuario',
        'apellido': 'Prueba',
        'clave': clave,
      });
    });

    test('Inicia sesión correctamente', () async {
      adapter.statusCode = 200;
      adapter.responseData = loginResponse();

      final session = await repository.login(correo: correo, clave: clave);

      expect(session.isValid, isTrue);
      expect(session.usuario.correo, correo);
      expect(session.token, '20240000.token_simulado');

      expect(adapter.lastRequest!.method, 'POST');
      expect(adapter.lastRequest!.path, '/auth/login');

      expect(adapter.lastRequest!.headers['Authorization'], matricula);

      expect(adapter.lastRequest!.data, {'correo': correo, 'clave': clave});
    });

    test('Maneja correctamente un correo duplicado', () async {
      adapter.statusCode = 409;

      adapter.responseData = {'ok': false, 'error': 'El correo ya existe'};

      await expectLater(
        repository.register(
          correo: correo,
          nombre: 'Usuario',
          apellido: 'Prueba',
          clave: clave,
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            409,
          ),
        ),
      );
    });

    test('Rechaza credenciales incorrectas', () async {
      adapter.statusCode = 401;

      adapter.responseData = {
        'ok': false,
        'error': 'Correo o clave incorrectos',
      };

      await expectLater(
        repository.login(correo: correo, clave: clave),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.sessionInvalid, 'sessionInvalid', false),
        ),
      );
    });

    test('Conserva el tiempo de espera de HTTP 429', () async {
      adapter.statusCode = 429;

      adapter.responseData = {
        'ok': false,
        'codigo': 'RATE_LIMIT',
        'error': 'Demasiadas solicitudes',
        'reintentar_en': 30,
      };

      adapter.responseHeaders['retry-after'] = ['45'];

      await expectLater(
        repository.login(correo: correo, clave: clave),
        throwsA(
          isA<ApiException>()
              .having((error) => error.isRateLimited, 'isRateLimited', true)
              .having((error) => error.retryAfter, 'retryAfter', 45),
        ),
      );
    });

    test('Rechaza una respuesta de login incompleta', () async {
      adapter.statusCode = 200;

      adapter.responseData = {'ok': true, 'mensaje': 'Sesión iniciada'};

      await expectLater(
        repository.login(correo: correo, clave: clave),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'INVALID_RESPONSE',
          ),
        ),
      );
    });

    test('Rechaza una sesión expirada', () async {
      adapter.statusCode = 200;

      adapter.responseData = loginResponse(
        expiration: DateTime.now().subtract(const Duration(hours: 1)),
      );

      await expectLater(
        repository.login(correo: correo, clave: clave),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'INVALID_SESSION',
          ),
        ),
      );
    });

    test('Rechaza una respuesta de registro incorrecta', () async {
      adapter.statusCode = 201;

      adapter.responseData = {'ok': true, 'usuario': null};

      await expectLater(
        repository.register(
          correo: correo,
          nombre: 'Usuario',
          apellido: 'Prueba',
          clave: clave,
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'INVALID_RESPONSE',
          ),
        ),
      );
    });
  });
}
