// COM-002: lectura real de `GET /videos` (una sola solicitud).
//
// Solo se ejecuta con la variable de entorno API_TEST_MATRICULA. No muestra
// la matrícula: solo el código HTTP, la cantidad de videos y el formato.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client.dart';
import 'package:facturacion_electronica/features/videos/data/models/video_model.dart';

void main() {
  final matricula = Platform.environment['API_TEST_MATRICULA'] ?? '';

  test(
    'GET /videos real devuelve un catálogo con el formato del contrato',
    () async {
      final dio = ApiClient.create(
        getMatricula: () => matricula,
        getToken: () => null,
        log: (message) => debugPrint(message),
      );

      addTearDown(() => dio.close(force: true));

      final response = await dio.get<dynamic>(
        ApiEndpoints.videos,
        options: ApiAuth.options(ApiAuthMode.matricula),
      );

      expect(response.statusCode, 200);

      final data = response.data as Map<String, dynamic>;
      final raw = data['videos'] as List;
      final videos = VideoModel.listFromResponse(data);

      debugPrint('Claves de la respuesta: ${data.keys.toList()}');
      debugPrint('Videos recibidos: ${raw.length}; válidos: ${videos.length}');

      if (raw.isNotEmpty) {
        debugPrint('Claves de cada video: ${(raw.first as Map).keys.toList()}');
      }

      for (final video in videos) {
        debugPrint(
          '- ${video.codigoYoutube} | miniatura: ${video.miniatura?.host} | '
          'url: ${video.url?.host}',
        );
      }
    },
    skip: matricula.isEmpty ? 'Prueba real no habilitada.' : false,
  );
}
