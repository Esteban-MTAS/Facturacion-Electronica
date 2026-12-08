import 'package:dio/dio.dart';

import '../errors/api_error_handler.dart';
import '../errors/api_exception.dart';

/// Lectura común de las respuestas `{ok, ...}` del contrato OpenAPI.
///
/// Los módulos nuevos (productos, historial, dashboard, perfil, noticias y
/// foro) la usan para no repetir la validación en cada datasource.
abstract final class ApiResponse {
  /// Devuelve el cuerpo si el código es uno de [statuses] y `ok` es `true`.
  ///
  /// Lanza `INVALID_RESPONSE` en cualquier otro caso.
  static Map<String, dynamic> requireOk(
    Response<dynamic> response, {
    List<int> statuses = const [200],
  }) {
    final data = response.data;
    if (!statuses.contains(response.statusCode) ||
        data is! Map<String, dynamic> ||
        data['ok'] != true) {
      throw invalid(response.statusCode);
    }
    return data;
  }

  /// Ejecuta [read] y convierte los errores de formato en
  /// `INVALID_RESPONSE`.
  static T parse<T>(int? statusCode, T Function() read) {
    try {
      return read();
    } on FormatException {
      throw invalid(statusCode);
    } on TypeError {
      throw invalid(statusCode);
    }
  }

  static ApiException invalid(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}

/// Convierte los `DioException` de [request] en [ApiException] con el
/// mensaje de la API.
Future<T> guardApi<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (error) {
    final failure = error.error;
    throw failure is ApiException ? failure : ApiErrorHandler.handle(error);
  }
}
