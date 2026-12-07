import 'dart:convert';

import 'package:dio/dio.dart';

import '../network/api_auth_mode.dart';
import 'api_exception.dart';

abstract final class ApiErrorHandler {
  /// Mensaje por defecto de HTTP 404 cuando el servidor no envía `error`.
  static const notFoundMessage = 'Recurso no encontrado.';

  /// Mensaje por defecto de HTTP 401 cuando el servidor no envía `error`.
  static const unauthorizedMessage = 'Autenticación no válida.';

  static ApiException handle(DioException exception) {
    final response = exception.response;
    final statusCode = response?.statusCode;

    final data = _parseData(response?.data);

    final code = data['codigo']?.toString();
    final serverMessage = data['error']?.toString();

    final retryHeader = int.tryParse(
      response?.headers.value('retry-after') ?? '',
    );

    final retryBody = int.tryParse(data['reintentar_en']?.toString() ?? '');

    final retryAfter = [
      ?retryHeader,
      ?retryBody,
      0,
    ].reduce((a, b) => a > b ? a : b);

    final authMode = exception.requestOptions.extra[ApiAuth.modeKey];

    final authorization = exception.requestOptions.headers.entries
        .where((entry) => entry.key.toLowerCase() == 'authorization')
        .map((entry) => entry.value.toString())
        .firstOrNull;

    final usedSession =
        authMode == ApiAuthMode.session ||
        (authMode == ApiAuthMode.matriculaOrSession &&
            (authorization?.contains('.') ?? false));

    return ApiException(
      message: statusCode == 429
          ? 'Demasiadas solicitudes. Intenta más tarde.'
          : serverMessage ?? _defaultMessage(exception.type, statusCode),
      code: code,
      statusCode: statusCode,
      retryAfter: statusCode == 429 ? (retryAfter > 0 ? retryAfter : 60) : null,
      sessionInvalid: statusCode == 401 && usedSession,
    );
  }

  static Map<String, dynamic> _parseData(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data;
    }

    try {
      if (data is List<int>) {
        data = utf8.decode(data);
      }

      if (data is String) {
        final decoded = jsonDecode(data);

        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (_) {
      return {};
    }

    return {};
  }

  static String _defaultMessage(DioExceptionType type, int? statusCode) {
    switch (type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Se agotó el tiempo de espera.';

      case DioExceptionType.connectionError:
        return 'No se pudo establecer conexión.';

      case DioExceptionType.cancel:
        return 'La solicitud fue cancelada.';

      case DioExceptionType.badCertificate:
        return 'No se pudo verificar la seguridad del servidor.';

      default:
        return switch (statusCode) {
          400 => 'Solicitud incorrecta.',
          401 => unauthorizedMessage,
          403 => 'No tienes permiso para esta operación.',
          404 => notFoundMessage,
          409 => 'Existe un conflicto con los datos.',
          410 => 'El enlace ha expirado.',
          413 => 'El archivo supera el tamaño permitido.',
          422 => 'Verifica los datos proporcionados.',
          429 => 'Demasiadas solicitudes.',
          500 => 'Error interno del servidor.',
          502 => 'Error de comunicación con el servicio externo.',
          503 => 'Servicio temporalmente no disponible.',
          _ => 'No se pudo completar la solicitud.',
        };
    }
  }
}
