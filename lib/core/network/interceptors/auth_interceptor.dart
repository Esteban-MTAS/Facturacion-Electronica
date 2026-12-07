import 'package:dio/dio.dart';

import '../../config/api_config.dart';
import '../../errors/api_exception.dart';
import '../api_auth_mode.dart';

class AuthInterceptor extends Interceptor {
  static const String usedSessionKey = 'used_session_token';

  final String Function() getMatricula;
  final String? Function() getToken;

  AuthInterceptor({required this.getMatricula, required this.getToken});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[usedSessionKey] = false;
    options.extra[ApiAuth.explicitSessionKey] = false;

    // El token explícito se retira de inmediato para que no quede en
    // `extra`, incluso si la solicitud termina rechazada.
    final explicitToken = options.extra.remove(ApiAuth.explicitTokenKey);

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

    if (explicitToken != null &&
        (mode != ApiAuthMode.session || explicitToken is! String)) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Autorización explícita no válida.',
        ),
      );
      return;
    }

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
        if (explicitToken is String) {
          authorization = explicitToken.trim();
          options.extra[ApiAuth.explicitSessionKey] = true;
        } else {
          authorization = token;
        }
        options.extra[usedSessionKey] = true;
        break;

      case ApiAuthMode.matriculaOrSession:
        if (token != null && token.isNotEmpty) {
          authorization = token;
          options.extra[usedSessionKey] = true;
        } else {
          authorization = matricula;
        }
        break;

      case ApiAuthMode.none:
        handler.next(options);
        return;
    }

    final usesMatricula =
        mode == ApiAuthMode.matricula ||
        (mode == ApiAuthMode.matriculaOrSession &&
            options.extra[usedSessionKey] != true);

    if (usesMatricula && matricula.isEmpty) {
      // La APK se compiló sin `API_MATRICULA` (--dart-define-from-file).
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'Matrícula de la API no configurada.',
          error: const ApiException(
            message:
                'Esta versión de la aplicación no tiene configurada la '
                'matrícula de la API.',
            code: 'API_NOT_CONFIGURED',
          ),
        ),
      );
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
