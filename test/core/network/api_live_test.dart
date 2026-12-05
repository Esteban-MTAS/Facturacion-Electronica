import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';

void main() {
  final matricula = Platform.environment['API_TEST_MATRICULA'] ?? '';

  test('Conexión real con la API de facturación', () async {
    final dio = ApiClient.create(
      getMatricula: () => matricula,
      getToken: () => null,
      log: (message) => debugPrint(message),
    );

    addTearDown(() => dio.close(force: true));

    final response = await dio.get<Map<String, dynamic>>(
      ApiEndpoints.catalog('tasas_itbis'),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    expect(response.statusCode, 200);
    expect(response.data, isNotNull);
    expect(response.data!['ok'], isTrue);
    expect(response.data!['items'], isA<List>());
    expect(response.data!['items'], isNotEmpty);

    debugPrint('Conexión real establecida correctamente.');

    debugPrint('Catálogo: ${response.data!['catalogo']}');

    debugPrint('Total de registros: ${response.data!['total']}');
  }, skip: matricula.isEmpty ? 'Prueba real no habilitada.' : false);
}
