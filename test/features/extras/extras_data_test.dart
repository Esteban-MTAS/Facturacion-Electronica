// EXT-001: lectura de /tasas y /empresa con un adaptador HTTP simulado. No se
// llama a la API real.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/config/api_config.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/company/data/company_repository_impl.dart';
import 'package:facturacion_electronica/features/company/domain/company.dart';
import 'package:facturacion_electronica/features/rates/data/exchange_rates_repository_impl.dart';

class _Adapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  int statusCode = 200;
  Object body = {'ok': true};

  RequestOptions get last => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

// Forma real de GET /tasas (comprobada el 8 de diciembre de 2026).
const _tasas = {
  'ok': true,
  'base': 'DOP',
  'actualizado': '2026-12-07T20:02:31-04:00',
  'fuente': 'open.er-api.com (referencial)',
  'tasas': [
    {
      'moneda': 'EUR',
      'nombre': 'Euro',
      'dop_por_unidad': 66.5,
      'unidad_por_dop': 0.015,
    },
    {
      'moneda': 'USD',
      'nombre': 'Dólar estadounidense',
      'dop_por_unidad': 61.315838,
      'unidad_por_dop': 0.016309,
    },
    {'moneda': 'XXX', 'nombre': 'Sin tasa'},
  ],
};

const _empresa = {
  'configurada': true,
  'nombre': 'Duo 404 SRL',
  'nombre_comercial': 'Duo 404',
  'direccion': 'Calle Duarte 12',
  'telefono': '809-555-4321',
  'correo': 'ventas@duo404.test',
  'sitio_web': 'https://duo404.test',
  'rnc_impreso': '130000000',
  'logo_url': null,
  'usa_logo_por_defecto': true,
  'logo_por_defecto_url': 'https://ejemplo.test/defecto.png',
  'actualizado': '2026-12-08T10:00:00-04:00',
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

  group('Tasas de cambio (EXT-001)', () {
    test('lee las tasas y descarta las que no tienen valor', () async {
      adapter.body = _tasas;
      final rates = await ExchangeRatesRepositoryImpl(dio).fetchRates();

      expect(rates.base, 'DOP');
      expect(rates.tasas.map((t) => t.moneda), ['EUR', 'USD']);
      expect(rates.monedas, ['DOP', 'EUR', 'USD']);
      expect(rates.conversion, isNull);
      expect(rates.actualizado, isNotNull);
      expect(adapter.last.path, '/tasas');
      expect(adapter.last.queryParameters, isEmpty);
      expect(
        adapter.last.headers[ApiConfig.authorizationHeader],
        '20240000.token_simulado',
      );
    });

    test('la conversión envía monto, de y a sin usar double', () async {
      adapter.body = {
        ..._tasas,
        'conversion': {
          'monto': 100.5,
          'de': 'USD',
          'a': 'DOP',
          'resultado': 6162.24,
          'tasa': 61.315838,
        },
      };
      final rates = await ExchangeRatesRepositoryImpl(dio)
          .convert(montoCentesimas: 10050, de: 'USD', a: 'DOP');

      expect(adapter.last.queryParameters, {
        'monto': '100.5',
        'de': 'USD',
        'a': 'DOP',
      });
      expect(rates.conversion!.resultado, 6162.24);
      expect(rates.conversion!.de, 'USD');
    });

    test('una respuesta sin lista de tasas es inválida', () async {
      adapter.body = {'ok': true, 'base': 'DOP'};
      await expectLater(
        ExchangeRatesRepositoryImpl(dio).fetchRates(),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'INVALID_RESPONSE'),
        ),
      );
    });
  });

  group('Mi empresa (EXT-001)', () {
    test('GET /empresa lee MiEmpresa con token de sesión', () async {
      adapter.body = {'ok': true, 'empresa': _empresa};
      final company = await CompanyRepositoryImpl(dio).fetch();

      expect(company.configurada, isTrue);
      expect(company.nombre, 'Duo 404 SRL');
      expect(company.rncImpreso, '130000000');
      expect(company.logoUrl, isNull);
      expect(company.logoVisible, 'https://ejemplo.test/defecto.png');
      expect(adapter.last.path, '/empresa');
      expect(
        adapter.last.headers[ApiConfig.authorizationHeader],
        '20240000.token_simulado',
      );
    });

    test('PUT /empresa envía todos los campos; uno vacío lo borra', () async {
      adapter.body = {'ok': true, 'empresa': _empresa};
      await CompanyRepositoryImpl(dio).update(
        const CompanyInput(
          nombre: ' Duo 404 SRL ',
          nombreComercial: 'Duo 404',
          correo: 'ventas@duo404.test',
        ),
      );

      expect(adapter.last.method, 'PUT');
      expect(adapter.last.data, {
        'nombre': 'Duo 404 SRL',
        'nombre_comercial': 'Duo 404',
        'direccion': '',
        'telefono': '',
        'correo': 'ventas@duo404.test',
        'sitio_web': '',
      });
    });

    test('POST /empresa/logo sube el campo logo y devuelve la URL', () async {
      adapter
        ..statusCode = 201
        ..body = {'ok': true, 'logo_url': 'https://ejemplo.test/logo.png'};
      final url = await CompanyRepositoryImpl(dio)
          .uploadLogo(bytes: [1, 2, 3], filename: 'logo.png');

      expect(url, 'https://ejemplo.test/logo.png');
      expect(adapter.last.path, '/empresa/logo');
      final form = adapter.last.data as FormData;
      expect(form.files.single.key, 'logo');
      expect(form.files.single.value.contentType.toString(), 'image/png');
    });

    test('un 422 se convierte en ApiException con el mensaje', () async {
      adapter
        ..statusCode = 422
        ..body = {'ok': false, 'error': 'El correo no es válido.'};

      await expectLater(
        CompanyRepositoryImpl(dio).update(const CompanyInput(nombre: 'Duo')),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
