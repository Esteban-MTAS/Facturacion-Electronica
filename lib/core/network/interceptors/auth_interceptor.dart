import 'package:dio/dio.dart';

import '../../config/api_config.dart';
import '../api_auth_mode.dart';

class AuthInterceptor extends Interceptor {
  final String Function() getMatricula;
  final String? Function() getToken;

  AuthInterceptor({required this.getMatricula, required this.getToken});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final baseUri = Uri.parse(ApiConfig.baseUrl);
    final requestUri = options.uri;

    final sameOrigin =
        requestUri.scheme == baseUri.scheme &&
        requestUri.host == baseUri.host &&
        requestUri.port == baseUri.port;

    final validPath =
        requestUri.path == baseUri.path ||
        requestUri.path.startsWith('${baseUri.path}/');

    if (!sameOrigin || !validPath) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Destino HTTP no autorizado.',
        ),
        true,
      );
      return;
    }

    options.followRedirects = false;

    options.headers.removeWhere(
      (key, value) => key.toLowerCase() == 'authorization',
    );

    final mode = options.extra[ApiAuth.modeKey];

    if (mode is! ApiAuthMode) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Modo de autenticación no especificado.',
        ),
      );
      return;
    }

    final matricula = getMatricula().trim();
    final token = getToken()?.trim();

    String? authorization;

    switch (mode) {
      case ApiAuthMode.matricula:
        authorization = matricula;
        break;

      case ApiAuthMode.session:
        authorization = token;
        break;

      case ApiAuthMode.matriculaOrSession:
        authorization = token != null && token.isNotEmpty ? token : matricula;
        break;

      case ApiAuthMode.none:
        handler.next(options);
        return;
    }

    if (authorization == null || authorization.isEmpty) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'No hay credenciales disponibles.',
        ),
      );
      return;
    }

    options.headers[ApiConfig.authorizationHeader] = authorization;

    handler.next(options);
  }
}
