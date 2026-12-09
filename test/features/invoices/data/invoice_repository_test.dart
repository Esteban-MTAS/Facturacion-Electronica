// FAC-001: solicitudes y respuestas de `GET /catalogos` y
// `POST /facturas/calcular` con un adaptador HTTP simulado.
//
// Las respuestas son copias reducidas de las reales del 7 de diciembre de
// 2026. Ninguna prueba llama a la API.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/invoices/data/datasources/invoice_remote_data_source.dart';
import 'package:facturacion_electronica/features/invoices/data/models/invoice_request.dart';
import 'package:facturacion_electronica/features/invoices/data/repositories/invoice_repository_impl.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_draft.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_totals.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';

import '../../../support/invoice_test_doubles.dart';

const _catalogosResponse = {
  'ok': true,
  'catalogos': {
    'tipos_ecf': [
      {
        'codigo': '31',
        'nombre': 'Factura de Crédito Fiscal',
        'uso': 'Ventas a empresas (requiere RNC). POST /facturas',
      },
      {
        'codigo': '32',
        'nombre': 'Factura de Consumo',
        'uso': 'Consumidor final (receptor opcional). POST /facturas',
      },
      {'codigo': '34', 'nombre': 'Nota de Crédito', 'uso': '…'},
      {'codigo': '44', 'nombre': 'Regímenes Especiales', 'uso': '…'},
    ],
    'formas_pago': [
      {'codigo': 1, 'nombre': 'Efectivo'},
      {'codigo': 4, 'nombre': 'Tarjeta de Crédito'},
    ],
    'tipos_pago': [
      {'codigo': 1, 'nombre': 'Contado'},
      {'codigo': 2, 'nombre': 'Crédito'},
    ],
    'tasas_itbis': [
      {'codigo': 18, 'nombre': 'ITBIS 18% (estándar)'},
      {'codigo': 16, 'nombre': 'ITBIS 16% (reducido)'},
      {'codigo': 0, 'nombre': 'Exento de ITBIS'},
      {'codigo': 5, 'nombre': 'Tasa desconocida'},
    ],
    'bien_servicio': [
      {'codigo': 1, 'nombre': 'Bien (producto)'},
      {'codigo': 2, 'nombre': 'Servicio'},
    ],
    // Las provincias mezclan códigos de texto y numéricos: no se leen.
    'provincias': [
      {'codigo': '010000', 'nombre': 'Distrito Nacional'},
      {'codigo': 100000, 'nombre': 'Independencia'},
    ],
  },
};

const _calculoResponse = {
  'ok': true,
  'calculo': {
    'tipo_ecf': '32',
    'items': [
      {
        'linea': 1,
        'descripcion': 'A',
        'cantidad': 3,
        'precio_unitario': 33.33,
        'descuento': 0,
        'tasa_itbis': 18,
        'itbis': 18,
        'subtotal': 99.99,
      },
      {
        'linea': 2,
        'descripcion': 'B',
        'cantidad': 1,
        'precio_unitario': 40,
        'descuento': 5,
        'tasa_itbis': 0,
        'itbis': 0,
        'subtotal': 35,
      },
      {
        'linea': 3,
        'descripcion': 'C',
        'cantidad': 2.5,
        'precio_unitario': 10.01,
        'descuento': 1.5,
        'tasa_itbis': 16,
        'itbis': 3.76,
        'subtotal': 23.53,
      },
    ],
    'cantidad_items': 3,
    'descuentos': 6.5,
    'gravado_18': 99.99,
    'gravado_16': 23.53,
    'exento': 35,
    'subtotal': 158.52,
    'itbis_18': 18,
    'itbis_16': 3.76,
    'total_itbis': 21.76,
    'total': 180.28,
    'envio_dgii': 'RFCE (resumen factura consumo)',
    'valida_para_emitir': true,
    'avisos': <String>[],
  },
};

class _InvoiceHttpAdapter implements HttpClientAdapter {
  int requests = 0;
  RequestOptions? lastRequest;
  Object? lastBody;

  int statusCode = 200;
  Object? body;
  Map<String, List<String>> headers = {
    'content-type': ['application/json'],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    lastRequest = options;

    if (requestStream != null) {
      final bytes = await requestStream.expand((chunk) => chunk).toList();
      lastBody = jsonDecode(utf8.decode(bytes));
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
  late _InvoiceHttpAdapter adapter;
  late InvoiceRepositoryImpl repository;
  String? token;

  setUp(() {
    token = '20240000.token_simulado';
    adapter = _InvoiceHttpAdapter();
    dio = ApiClient.create(
      getMatricula: () => '20240000',
      getToken: () => token,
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

  group('GET /catalogos', () {
    test('lee las listas del formulario con el token de la sesión', () async {
      adapter.body = _catalogosResponse;

      final catalogs = await repository.fetchCatalogs();

      expect(adapter.lastRequest!.path, '/catalogos');
      expect(adapter.lastRequest!.method, 'GET');
      expect(
        adapter.lastRequest!.headers['Authorization'],
        '20240000.token_simulado',
      );

      expect(catalogs.types.map((info) => info.type), [
        InvoiceType.creditoFiscal,
        InvoiceType.consumo,
      ]);
      expect(
        catalogs.typeInfo(InvoiceType.consumo)!.name,
        'Factura de Consumo',
      );
      expect(catalogs.formasPago.map((o) => o.code), [1, 4]);
      expect(catalogs.tiposPago.map((o) => o.name), ['Contado', 'Crédito']);
      // Solo las tasas del contrato.
      expect(catalogs.tasasItbis.map((o) => o.code), [18, 16, 0]);
      expect(catalogs.bienServicio.length, 2);
    });

    test('sin sesión usa la matrícula', () async {
      token = null;
      adapter.body = _catalogosResponse;

      await repository.fetchCatalogs();

      expect(adapter.lastRequest!.headers['Authorization'], '20240000');
    });

    test('catálogos ausentes o incompletos: respuesta no válida', () async {
      for (final body in [
        {'ok': true},
        {
          'ok': true,
          'catalogos': {'tipos_ecf': <Object>[]},
        },
        {'ok': true, 'catalogos': 'texto'},
      ]) {
        adapter.body = body;

        await expectLater(
          repository.fetchCatalogs(),
          throwsA(apiException(code: 'INVALID_RESPONSE')),
          reason: '$body',
        );
      }
    });

    test('un error HTTP se convierte en ApiException con el mensaje', () async {
      adapter
        ..statusCode = 503
        ..body = {
          'ok': false,
          'error': 'Servicio no disponible',
          'codigo': 'X',
        };

      await expectLater(
        repository.fetchCatalogs(),
        throwsA(
          apiException(statusCode: 503)
              .having((e) => e.message, 'message', 'Servicio no disponible'),
        ),
      );
    });
  });

  group('POST /facturas/calcular', () {
    final draft = InvoiceDraft(
      lines: [
        fakeLine(descripcion: 'A', quantity: 300, unitPrice: 3333),
        fakeLine(
          descripcion: 'B',
          quantity: 100,
          unitPrice: 4000,
          itbisRate: 0,
          discount: 500,
        ),
        fakeLine(
          descripcion: 'C',
          quantity: 250,
          unitPrice: 1001,
          itbisRate: 16,
          discount: 150,
          kind: ItemKind.servicio,
        ),
      ],
    );

    test('envía tipo e items y lee el cálculo', () async {
      adapter.body = _calculoResponse;

      final result = await repository.calculate(draft);

      expect(adapter.lastRequest!.path, '/facturas/calcular');
      expect(adapter.lastRequest!.method, 'POST');
      expect(adapter.lastBody, {
        'tipo_ecf': '32',
        'items': [
          {
            'descripcion': 'A',
            'cantidad': 3,
            'precio_unitario': 33.33,
            'tasa_itbis': 18,
            'bien_servicio': 1,
          },
          {
            'descripcion': 'B',
            'cantidad': 1,
            'precio_unitario': 40,
            'tasa_itbis': 0,
            'bien_servicio': 1,
            'descuento': 5,
          },
          {
            'descripcion': 'C',
            'cantidad': 2.5,
            'precio_unitario': 10.01,
            'tasa_itbis': 16,
            'bien_servicio': 2,
            'descuento': 1.5,
          },
        ],
      });

      expect(result.totals.lines, const [
        LineTotals(subtotal: 9999, itbis: 1800),
        LineTotals(subtotal: 3500, itbis: 0),
        LineTotals(subtotal: 2353, itbis: 376),
      ]);
      expect(result.totals.total, 18028);
      expect(result.totals.descuentos, 650);
      expect(result.envioDgii, 'RFCE (resumen factura consumo)');
      expect(result.validaParaEmitir, isTrue);
      expect(result.avisos, isEmpty);
    });

    test('incluye el RNC solo cuando tiene formato válido', () async {
      adapter.body = _calculoResponse;

      await repository.calculate(draft.copyWith(rnc: '1318806'));
      expect((adapter.lastBody as Map).containsKey('rnc_receptor'), isFalse);

      await repository.calculate(
        draft.copyWith(type: InvoiceType.creditoFiscal, rnc: '1-31-88068-1'),
      );
      expect((adapter.lastBody as Map)['rnc_receptor'], '131880681');
      expect((adapter.lastBody as Map)['tipo_ecf'], '31');
    });

    test('avisos y factura no válida para emitir', () async {
      final calculo =
          Map<String, Object?>.of(
              _calculoResponse['calculo']! as Map<String, Object?>,
            )
            ..['valida_para_emitir'] = false
            ..['avisos'] = [
              'e-CF 31 requiere rnc_receptor y razon_social_receptor.',
            ];
      adapter.body = {'ok': true, 'calculo': calculo};

      final result = await repository.calculate(draft);

      expect(result.validaParaEmitir, isFalse);
      expect(result.avisos.single, contains('rnc_receptor'));
    });

    test('falta un monto: respuesta no válida', () async {
      final calculo = Map<String, Object?>.of(
        _calculoResponse['calculo']! as Map<String, Object?>,
      )..remove('total');
      adapter.body = {'ok': true, 'calculo': calculo};

      await expectLater(
        repository.calculate(draft),
        throwsA(apiException(code: 'INVALID_RESPONSE')),
      );
    });

    test('HTTP 422 muestra el error de la API', () async {
      adapter
        ..statusCode = 422
        ..body = {
          'ok': false,
          'error': 'Item #1: el descuento supera el monto',
        };

      await expectLater(
        repository.calculate(draft),
        throwsA(
          apiException(statusCode: 422).having(
            (e) => e.message,
            'message',
            'Item #1: el descuento supera el monto',
          ),
        ),
      );
    });

    test('HTTP 429 bloquea las siguientes solicitudes', () async {
      adapter
        ..statusCode = 429
        ..headers = {
          'content-type': ['application/json'],
          'retry-after': ['30'],
        }
        ..body = {'ok': false, 'error': 'Demasiadas', 'codigo': 'RATE_LIMIT'};

      await expectLater(
        repository.calculate(draft),
        throwsA(apiException(statusCode: 429)),
      );

      adapter
        ..statusCode = 200
        ..body = _calculoResponse;

      await expectLater(
        repository.calculate(draft),
        throwsA(apiException(code: 'RATE_LIMIT')),
      );
      expect(adapter.requests, 1);
    });
  });

  group('InvoiceRequest.issue (para FAC-003)', () {
    test('campos de FacturaNueva sin la ubicación', () {
      final fields = InvoiceRequest.issue(
        InvoiceDraft(
          type: InvoiceType.creditoFiscal,
          rnc: '131880681',
          razonSocial: '  EMPRESA EJEMPLO SRL ',
          direccion: 'Av. Las Américas',
          lines: [fakeLine(quantity: 100, unitPrice: 500000)],
          tipoPago: 2,
          formaPago: 4,
          notas: 'Entrega en la mañana',
        ),
      );

      expect(fields, {
        'tipo_ecf': '31',
        'rnc_receptor': '131880681',
        'razon_social_receptor': 'EMPRESA EJEMPLO SRL',
        'direccion_receptor': 'Av. Las Américas',
        'items': [
          {
            'descripcion': 'Refresco',
            'cantidad': 1,
            'precio_unitario': 5000,
            'tasa_itbis': 18,
            'bien_servicio': 1,
          },
        ],
        'tipo_pago': 2,
        'forma_pago': 4,
        'notas': 'Entrega en la mañana',
      });
      expect(fields.containsKey('latitud'), isFalse);
    });

    test('omite los campos opcionales vacíos', () {
      final fields = InvoiceRequest.issue(InvoiceDraft(lines: [fakeLine()]));

      expect(fields.keys, ['tipo_ecf', 'items', 'tipo_pago', 'forma_pago']);
    });
  });
}
