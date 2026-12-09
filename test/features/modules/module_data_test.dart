import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/config/api_config.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/dashboard/data/dashboard_repository_impl.dart';
import 'package:facturacion_electronica/features/forum/data/forum_repository_impl.dart';
import 'package:facturacion_electronica/features/invoices/data/datasources/invoice_history_remote_data_source.dart';
import 'package:facturacion_electronica/features/invoices/data/models/invoice_record_model.dart';
import 'package:facturacion_electronica/features/invoices/data/repositories/invoice_history_repository_impl.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/invoice_type.dart';
import 'package:facturacion_electronica/features/invoices/domain/entities/issued_invoice.dart';
import 'package:facturacion_electronica/features/news/data/news_repository_impl.dart';
import 'package:facturacion_electronica/features/products/data/datasources/product_remote_data_source.dart';
import 'package:facturacion_electronica/features/products/data/models/product_model.dart';
import 'package:facturacion_electronica/features/products/data/repositories/product_repository_impl.dart';
import 'package:facturacion_electronica/features/products/domain/entities/product.dart';

/// Adaptador HTTP simulado: no se realiza ninguna llamada real.
class _Adapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  int statusCode = 200;
  Object body = {'ok': true};
  String contentType = 'application/json';

  RequestOptions get last => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final payload = body;
    if (payload is Uint8List) {
      return ResponseBody.fromBytes(
        payload,
        statusCode,
        headers: {
          'content-type': [contentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(payload),
      statusCode,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _producto = {
  'id': 'p1',
  'nombre': 'Café molido 1 lb',
  'precio': 450.5,
  'codigo': 'CAF-01',
  'tasa_itbis': 18,
  'bien_servicio': 1,
  'activo': true,
};

const _factura = {
  'id': 'f1',
  'ncf': 'E320000000001',
  'tipo_ecf': '32',
  'tipo_nombre': 'Factura de Consumo',
  'fecha_emision': '2026-12-07',
  'receptor': {'rnc': '131880681', 'razon_social': 'EMPRESA EJEMPLO SRL'},
  'subtotal': 1000,
  'total_itbis': 180,
  'total': 1180,
  'estado_dgii': 'aceptado',
  'ubicacion': {'latitud': 18.4861, 'longitud': -69.9312},
  'items': [
    {
      'linea': 1,
      'descripcion': 'Café',
      'cantidad': 2,
      'precio_unitario': 500,
      'itbis': 180,
      'subtotal': 1000,
    },
  ],
  'adjuntos': [
    {'id': 'a1', 'categoria': 'foto', 'url': 'https://ejemplo.test/a1.jpg'},
    {'categoria': 'foto'},
  ],
};

void main() {
  late Dio dio;
  late _Adapter adapter;

  setUp(() {
    adapter = _Adapter();
    dio = ApiClient.create(
      getMatricula: () => '20240000',
      getToken: () => '20240000.token_simulado',
    )..httpClientAdapter = adapter;
  });

  tearDown(() => dio.close(force: true));

  group('Productos (PRO-001)', () {
    test('lee el objeto Producto en centavos', () {
      final product = ProductModel.fromJson(_producto);
      expect(product.precio, 45050);
      expect(product.kind, ItemKind.bien);
      expect(product.codigo, 'CAF-01');
      expect(product.activo, isTrue);
    });

    test('rechaza un producto sin precio', () {
      expect(
        () => ProductModel.fromJson({'id': 'p1', 'nombre': 'X'}),
        throwsFormatException,
      );
    });

    test('al crear omite los opcionales vacíos y al editar los borra', () {
      const input = ProductInput(nombre: ' Café ', precio: 45050);
      final create = ProductModel.toJson(input);
      expect(create, {
        'nombre': 'Café',
        'precio': 450.5,
        'tasa_itbis': 18,
        'bien_servicio': 1,
        'activo': true,
      });
      final update = ProductModel.toJson(input, forUpdate: true);
      expect(update['codigo'], '');
      expect(update['descripcion'], '');
    });

    test('GET /productos busca con q, por_pagina y token de sesión', () async {
      adapter.body = {
        'ok': true,
        'productos': [_producto],
      };
      final repository = ProductRepositoryImpl(ProductRemoteDataSource(dio));

      final list = await repository.fetchProducts(query: ' café ');

      expect(list.single.nombre, 'Café molido 1 lb');
      expect(adapter.last.path, '/productos');
      expect(adapter.last.queryParameters, {'por_pagina': 100, 'q': 'café'});
      expect(
        adapter.last.headers[ApiConfig.authorizationHeader],
        '20240000.token_simulado',
      );
    });

    test('un error HTTP se convierte en ApiException', () async {
      adapter
        ..statusCode = 422
        ..body = {'ok': false, 'error': 'Datos inválidos'};
      final repository = ProductRepositoryImpl(ProductRemoteDataSource(dio));

      await expectLater(
        repository.create(const ProductInput(nombre: 'X', precio: 100)),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('Mis facturas (HIS-001/002/003)', () {
    test('lee la factura con receptor, ubicación, ítems y adjuntos', () {
      final record = InvoiceRecordModel.fromJson(_factura);
      expect(record.total, 118000);
      expect(record.estado, DgiiStatus.aceptado);
      expect(record.razonSocialReceptor, 'EMPRESA EJEMPLO SRL');
      expect(record.hasLocation, isTrue);
      expect(record.items.single.cantidad, 200);
      // El adjunto sin id ni url se descarta.
      expect(record.adjuntos, hasLength(1));
    });

    test('GET /facturas pide la página con token de sesión', () async {
      adapter.body = {
        'ok': true,
        'total': 1,
        'pagina': 1,
        'facturas': [_factura],
      };
      final repository = InvoiceHistoryRepositoryImpl(
        InvoiceHistoryRemoteDataSource(dio),
      );

      final page = await repository.fetchPage(page: 1, perPage: 20);

      expect(page.facturas.single.ncf, 'E320000000001');
      expect(adapter.last.path, '/facturas');
      expect(adapter.last.queryParameters, {'pagina': 1, 'por_pagina': 20});
    });

    test('el PDF debe empezar por %PDF', () async {
      adapter
        ..body = Uint8List.fromList(utf8.encode('<html>error</html>'))
        ..contentType = 'application/pdf';
      final repository = InvoiceHistoryRepositoryImpl(
        InvoiceHistoryRemoteDataSource(dio),
      );

      await expectLater(
        repository.downloadPdf('f1'),
        throwsA(isA<ApiException>()),
      );

      adapter.body = Uint8List.fromList(utf8.encode('%PDF-1.4 ...'));
      final bytes = await repository.downloadPdf('f1');
      expect(adapter.last.path, '/facturas/f1/pdf');
      expect(utf8.decode(bytes.sublist(0, 4)), '%PDF');
    });

    test('compartir envía las horas de validez', () async {
      adapter.body = {
        'ok': true,
        'url': 'https://ejemplo.test/f/abc',
        'whatsapp_url': 'https://wa.me/?text=abc',
        'mailto_url': 'mailto:?body=abc',
      };
      final repository = InvoiceHistoryRepositoryImpl(
        InvoiceHistoryRemoteDataSource(dio),
      );

      final link = await repository.share('f1', hours: 72);

      expect(link.url, 'https://ejemplo.test/f/abc');
      expect(adapter.last.path, '/facturas/f1/compartir');
      expect(adapter.last.data, {'horas': 72});
    });
  });

  group('Dashboard, noticias y foro', () {
    test('lee /estadisticas en centavos', () {
      final stats = DashboardRepositoryImpl.parse({
        'ok': true,
        'resumen': {
          'facturas': 3,
          'total': 3540,
          'itbis': 540,
          'promedio': 1180,
          'factura_mayor': 1180,
          'clientes': 2,
          'productos': 4,
        },
        'por_estado': {'aceptado': 3},
        'por_mes': [
          {'periodo': '2026-12', 'cantidad': 3, 'total': 3540},
        ],
        'top_clientes': [
          {'nombre': 'EMPRESA EJEMPLO SRL', 'cantidad': 2, 'total': 2360},
        ],
        'top_productos': [
          {'descripcion': 'Café', 'veces': 3, 'total': 1500},
        ],
      });

      expect(stats.facturas, 3);
      expect(stats.total, 354000);
      expect(stats.porEstado, {'aceptado': 3});
      expect(stats.topClientes.single.cantidad, 2);
      expect(stats.topProductos.single.nombre, 'Café');
      expect(stats.topProductos.single.cantidad, 3);
    });

    test('/estadisticas sin resumen es una respuesta inválida', () {
      expect(
        () => DashboardRepositoryImpl.parse({'ok': true}),
        throwsFormatException,
      );
    });

    test('lee una noticia y exige su id', () {
      final item = NewsRepositoryImpl.fromJson({
        'id': 7,
        'titulo': 'Nuevo plazo',
        'descripcion': 'Resumen',
        'fecha': '2026-12-01',
      });
      expect(item.id, 7);
      expect(item.fecha, DateTime(2026, 12, 1));
      expect(
        () => NewsRepositoryImpl.fromJson({'titulo': 'Sin id'}),
        throwsFormatException,
      );
    });

    test('lee una pregunta del foro con sus respuestas', () {
      final question = ForumRepositoryImpl.questionFromJson({
        'id': 'q1',
        'titulo': '¿Cómo anulo?',
        'contenido': 'Detalle',
        'autor': 'Ana',
        'respuestas': [
          {'id': 'r1', 'contenido': 'Con una nota de crédito.'},
        ],
      });
      expect(question.respuestas.single.autor, 'Anónimo');
      expect(question.totalRespuestas, 1);
    });
  });
}
