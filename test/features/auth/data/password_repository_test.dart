// AUTH-003: contrato de `POST /auth/reset` y `POST /auth/cambiar-clave`.
//
// Todas las respuestas son simuladas; ninguna prueba llama a la API real.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:facturacion_electronica/features/auth/data/models/change_password_request.dart';
import 'package:facturacion_electronica/features/auth/data/models/password_reset_request.dart';
import 'package:facturacion_electronica/features/auth/data/repositories/auth_repository_impl.dart';

import '../../../support/auth_test_doubles.dart';

const _matricula = '20240000';
const _correo = 'prueba@example.com';
const _nueva = 'clave_nueva_simulada';
const _actual = 'clave_simulada';

class _PasswordAdapter implements HttpClientAdapter {
  int statusCode = 200;
  Object? body = {'ok': true};
  Map<String, List<String>> headers = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  final List<RequestOptions> requests = [];
  final List<Object?> bodies = [];
  final List<bool> explicitTokenLeftInExtra = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    bodies.add(options.data);
    explicitTokenLeftInExtra.add(
      options.extra.containsKey(ApiAuth.explicitTokenKey),
    );

    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: headers,
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _PasswordAdapter adapter;
  late Dio dio;
  late AuthRepositoryImpl repository;
  late List<String> logs;

  setUp(() {
    adapter = _PasswordAdapter();
    logs = [];
    dio = ApiClient.create(
      getMatricula: () => _matricula,
      getToken: () => null,
      log: logs.add,
    );
    dio.httpClientAdapter = adapter;
    repository = AuthRepositoryImpl(AuthRemoteDataSource(dio));
  });

  tearDown(() => dio.close(force: true));

  group('Modelos', () {
    test('PasswordResetRequest envía solo el correo, sin espacios', () {
      expect(const PasswordResetRequest(correo: '  $_correo ').toJson(), {
        'correo': _correo,
      });
    });

    test('ChangePasswordRequest omite «actual» si no se indica', () {
      expect(const ChangePasswordRequest(nueva: _nueva).toJson(), {
        'nueva': _nueva,
      });
      expect(const ChangePasswordRequest(nueva: _nueva, actual: '').toJson(), {
        'nueva': _nueva,
      });
      expect(
        const ChangePasswordRequest(nueva: _nueva, actual: _actual).toJson(),
        {'nueva': _nueva, 'actual': _actual},
      );
    });
  });

  group('POST /auth/reset', () {
    test('Usa la matrícula y devuelve la clave temporal', () async {
      adapter.body = {
        'ok': true,
        'mensaje': 'Clave temporal generada',
        'clave_temporal': fakeTemporaryPassword,
      };

      final result = await repository.resetPassword(correo: _correo);

      expect(result.claveTemporal, fakeTemporaryPassword);
      expect(result.mensaje, 'Clave temporal generada');

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/reset');
      expect(request.headers['Authorization'], _matricula);
      expect(adapter.bodies.single, {'correo': _correo});
    });

    test('Sin «mensaje» usa un texto por defecto', () async {
      adapter.body = {'ok': true, 'clave_temporal': fakeTemporaryPassword};

      final result = await repository.resetPassword(correo: _correo);

      expect(result.mensaje, 'Clave temporal generada.');
    });

    test('Una respuesta sin clave temporal no es válida', () async {
      adapter.body = {'ok': true, 'mensaje': 'Clave temporal generada'};

      await expectLater(
        repository.resetPassword(correo: _correo),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'INVALID_RESPONSE'),
        ),
      );
    });

    test('404 con mensaje del servidor lo conserva', () async {
      adapter
        ..statusCode = 404
        ..body = {
          'ok': false,
          'error': 'Correo no registrado',
          'codigo': 'NO_ENCONTRADO',
        };

      await expectLater(
        repository.resetPassword(correo: _correo),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Correo no registrado'),
        ),
      );
    });

    test('404 sin mensaje del servidor explica que no hay cuenta', () async {
      adapter
        ..statusCode = 404
        ..body = {};

      await expectLater(
        repository.resetPassword(correo: _correo),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'No hay ninguna cuenta registrada con ese correo.',
          ),
        ),
      );
    });

    test('429 respeta Retry-After y bloquea la siguiente solicitud', () async {
      adapter
        ..statusCode = 429
        ..body = {
          'ok': false,
          'error': 'Demasiadas solicitudes',
          'codigo': 'RATE_LIMIT',
          'reintentar_en': 42,
        }
        ..headers = {
          Headers.contentTypeHeader: [Headers.jsonContentType],
          'retry-after': ['42'],
        };

      await expectLater(
        repository.resetPassword(correo: _correo),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.retryAfter, 'retryAfter', 42),
        ),
      );

      // La segunda solicitud se rechaza en el cliente, sin llegar al servidor.
      await expectLater(
        repository.resetPassword(correo: _correo),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'RATE_LIMIT'),
        ),
      );
      expect(adapter.requests, hasLength(1));
    });

    test('Los logs no contienen el correo ni la clave temporal', () async {
      adapter.body = {'ok': true, 'clave_temporal': fakeTemporaryPassword};

      await repository.resetPassword(correo: _correo);

      expect(logs, isNotEmpty);
      for (final line in logs) {
        expect(line, isNot(contains(_correo)));
        expect(line, isNot(contains(fakeTemporaryPassword)));
      }
    });
  });

  group('POST /auth/cambiar-clave', () {
    test('Usa el token explícito y envía nueva y actual', () async {
      await repository.changePassword(
        token: fakeToken,
        nueva: _nueva,
        actual: _actual,
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/cambiar-clave');
      expect(request.headers['Authorization'], fakeToken);
      expect(adapter.bodies.single, {'nueva': _nueva, 'actual': _actual});
      expect(adapter.explicitTokenLeftInExtra.single, isFalse);
    });

    test('Sin contraseña actual no envía el campo', () async {
      await repository.changePassword(token: fakeToken, nueva: _nueva);

      expect(adapter.bodies.single, {'nueva': _nueva});
    });

    test('200 sin cuerpo definido se acepta', () async {
      adapter.body = {};

      await repository.changePassword(token: fakeToken, nueva: _nueva);

      expect(adapter.requests, hasLength(1));
    });

    test('ok: false se trata como error', () async {
      adapter.body = {'ok': false, 'error': 'La clave es muy corta'};

      await expectLater(
        repository.changePassword(token: fakeToken, nueva: _nueva),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'La clave es muy corta',
          ),
        ),
      );
    });

    test('Los logs no contienen contraseñas ni el token', () async {
      await repository.changePassword(
        token: fakeToken,
        nueva: _nueva,
        actual: _actual,
      );

      for (final line in logs) {
        expect(line, isNot(contains(_nueva)));
        expect(line, isNot(contains(_actual)));
        expect(line, isNot(contains(fakeToken)));
      }
    });

    test('Un 401 no invalida la sesión global automáticamente', () async {
      final container = ProviderContainer(
        overrides: [apiMatriculaProvider.overrideWithValue(_matricula)],
      );
      addTearDown(container.dispose);

      final appDio = container.read(apiClientProvider);
      appDio.httpClientAdapter = adapter
        ..statusCode = 401
        ..body = {'ok': false, 'error': 'Clave actual incorrecta'};

      container.read(apiSessionTokenProvider.notifier).setToken(fakeToken);

      final notified = <String>[];
      container
          .read(apiSessionInvalidationDispatcherProvider)
          .attach((token) async => notified.add(token));

      final remote = AuthRepositoryImpl(AuthRemoteDataSource(appDio));

      await expectLater(
        remote.changePassword(token: fakeToken, nueva: _nueva, actual: _actual),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );

      expect(notified, isEmpty);
      expect(container.read(apiSessionTokenProvider), fakeToken);
    });
  });
}
