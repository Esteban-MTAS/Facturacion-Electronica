// FAC-003: `POST /facturas` y `GET /facturas/{id}/estado` con un adaptador
// HTTP simulado. Ninguna prueba llama a la API ni emite facturas.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/invoices/data/datasources/invoice_remote_data_source.dart';
import 'package:facturacion_electronica/features/invoices/data/repositories/invoice_repository_impl.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';

import '../../../support/invoice_test_doubles.dart';
import '../../../support/location_test_doubles.dart';

class _Adapter implements HttpClientAdapter {
  int requests = 0;
  RequestOptions? last;
  int statusCode = 201;
  Object? body = _facturaResponse;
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

const _facturaResponse = {
  'ok': true,
  'factura': {
    'id': 'f-77',
    'uid': 'uid-1',
    'tipo_ecf': '31',
    'tipo_nombre': 'Factura de Crédito Fiscal',
    'ncf': 'E310000000123',
    'fecha_emision': '2026-12-07',
    'receptor': {
      'rnc': '131880681',
      'razon_social': 'EMPRESA EJEMPLO SRL',
      'direccion': '',
    },
    'subtotal': 100,
    'total_itbis': 18,
    'total': 118,
    'estado_dgii': 'enviado',
    'track_id': 'abc',
    'mensaje_dgii': null,
    'ubicacion': {'latitud': 18.4861, 'longitud': -69.9312},
  },
};

const _draft31 = InvoiceDraft(
  type: InvoiceType.creditoFiscal,
  rnc: '131-88068-1',
  razonSocial: 'EMPRESA EJEMPLO SRL',
);

void main() {
  late Dio dio;
  late _Adapter adapter;
  late InvoiceRepositoryImpl repository;
  final draft = _draft31.copyWith(lines: [fakeLine(quantity: 100)]);

  setUp(() {
    adapter = _Adapter();
    dio = ApiClient.create(
      getMatricula: () => '20240000',
      getToken: () => '20240000.token_simulado',
    )..httpClientAdapter = adapter;
    repository = InvoiceRepositoryImpl(InvoiceRemoteDataSource(dio));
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

  Future<IssuedInvoice> issue() =>
      repository.issue(draft, location: fakeGeoLocation(), uid: 'uid-1');

  group('POST /facturas', () {
    test('envía la factura, la ubicación y el uid con el token', () async {
      final invoice = await issue();

      final request = adapter.last!;
      expect(request.method, 'POST');
      expect(request.uri.path, '/apix/facturas');
      expect(request.headers['Authorization'], '20240000.token_simulado');

      final body = request.data as Map<String, dynamic>;
      expect(body['tipo_ecf'], '31');
      expect(body['rnc_receptor'], '131880681');
      expect(body['razon_social_receptor'], 'EMPRESA EJEMPLO SRL');
      expect(body['latitud'], 18.4861);
      expect(body['longitud'], -69.9312);
      expect(body['uid'], 'uid-1');
      expect(body['items'], hasLength(1));
      expect(body['tipo_pago'], 1);

      expect(invoice.id, 'f-77');
      expect(invoice.ncf, 'E310000000123');
      expect(invoice.total, 11800);
      expect(invoice.totalItbis, 1800);
      expect(invoice.estado, DgiiStatus.enviado);
      expect(invoice.razonSocialReceptor, 'EMPRESA EJEMPLO SRL');
      expect(invoice.rncReceptor, '131880681');
    });

    test('acepta 200 (factura ya emitida con el mismo uid)', () async {
      adapter.statusCode = 200;

      expect((await issue()).ncf, 'E310000000123');
    });

    test('sin factura o sin NCF → INVALID_RESPONSE', () async {
      adapter.body = {'ok': true};
      await expectLater(
        issue(),
        throwsA(apiException(code: 'INVALID_RESPONSE', statusCode: 201)),
      );

      adapter.body = {
        'ok': true,
        'factura': {'id': 'f-1', 'total': 1},
      };
      await expectLater(
        issue(),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });

    test('422 de validación usa el mensaje de la API', () async {
      adapter
        ..statusCode = 422
        ..body = {
          'ok': false,
          'error': 'e-CF 31 requiere rnc_receptor y razon_social_receptor.',
          'codigo': 'VALIDACION',
        };

      await expectLater(
        issue(),
        throwsA(
          apiException(statusCode: 422).having(
            (e) => e.message,
            'message',
            'e-CF 31 requiere rnc_receptor y razon_social_receptor.',
          ),
        ),
      );
    });

    test('502 (error con la DGII) y 503 (empresa sin configurar)', () async {
      adapter
        ..statusCode = 502
        ..body = {'ok': false, 'error': 'Error comunicando con DGII'};
      await expectLater(issue(), throwsA(apiException(statusCode: 502)));

      adapter
        ..statusCode = 503
        ..body = {'ok': false, 'error': 'Empresa no configurada'};
      await expectLater(issue(), throwsA(apiException(statusCode: 503)));
    });

    test('429: respeta Retry-After y no vuelve a enviar', () async {
      adapter
        ..statusCode = 429
        ..body = {
          'ok': false,
          'error': 'Demasiadas solicitudes: máximo 10 por minuto. Espere 42 s.',
          'codigo': 'RATE_LIMIT',
          'reintentar_en': 42,
        }
        ..headers = {
          'content-type': ['application/json'],
          'retry-after': ['42'],
        };

      await expectLater(
        issue(),
        throwsA(
          apiException(statusCode: 429)
              .having((e) => e.retryAfter, 'retryAfter', 42),
        ),
      );
      await expectLater(issue(), throwsA(apiException(statusCode: 429)));
      expect(adapter.requests, 1);
    });

    test('error de conexión', () async {
      adapter.failWith = DioExceptionType.connectionError;

      await expectLater(
        issue(),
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

  group('GET /facturas/{id}/estado', () {
    test('consulta con el token y lee el estado', () async {
      adapter
        ..statusCode = 200
        ..body = {
          'ok': true,
          'ncf': 'E310000000123',
          'track_id': 'abc',
          'estado_dgii': 'aceptado_obs',
          'nombre_estado': 'Aceptado condicional',
          'cambio': true,
          'es_final': true,
          'mensaje_dgii': 'Observación de prueba',
          'sugerencia': null,
        };

      final check = await repository.checkStatus('f-77');

      expect(adapter.last!.method, 'GET');
      expect(adapter.last!.uri.path, '/apix/facturas/f-77/estado');
      expect(adapter.last!.headers['Authorization'], '20240000.token_simulado');
      expect(check.estado, DgiiStatus.aceptadoConObservaciones);
      expect(check.esFinal, isTrue);
      expect(check.nombreEstado, 'Aceptado condicional');
      expect(check.mensajeDgii, 'Observación de prueba');
      expect(check.sugerencia, isNull);
    });

    test(
      'sin es_final o con un estado desconocido → INVALID_RESPONSE',
      () async {
        adapter
          ..statusCode = 200
          ..body = {'ok': true, 'estado_dgii': 'enviado'};
        await expectLater(
          repository.checkStatus('f-77'),
          throwsA(apiException(code: 'INVALID_RESPONSE')),
        );

        adapter.body = {'ok': true, 'estado_dgii': 'otro', 'es_final': false};
        await expectLater(
          repository.checkStatus('f-77'),
          throwsA(apiException(code: 'INVALID_RESPONSE')),
        );
      },
    );

    test('404', () async {
      adapter
        ..statusCode = 404
        ..body = {'ok': false, 'error': 'No encontrada'};

      await expectLater(
        repository.checkStatus('f-77'),
        throwsA(apiException(statusCode: 404)),
      );
    });
  });

  group('DgiiStatus', () {
    test('códigos y estados finales', () {
      expect(DgiiStatus.fromCode('enviado'), DgiiStatus.enviado);
      expect(DgiiStatus.fromCode('aceptado'), DgiiStatus.aceptado);
      expect(
        DgiiStatus.fromCode('aceptado_obs'),
        DgiiStatus.aceptadoConObservaciones,
      );
      expect(DgiiStatus.fromCode('rechazado'), DgiiStatus.rechazado);
      expect(DgiiStatus.fromCode(null), DgiiStatus.desconocido);
      expect(DgiiStatus.fromCode(''), DgiiStatus.desconocido);

      expect(DgiiStatus.enviado.isFinal, isFalse);
      expect(DgiiStatus.desconocido.isFinal, isFalse);
      expect(DgiiStatus.rechazado.isFinal, isTrue);
      expect(DgiiStatus.aceptadoConObservaciones.isAccepted, isTrue);
      expect(DgiiStatus.rechazado.isAccepted, isFalse);
    });
  });
}
