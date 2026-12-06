import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';

import 'api_auth_mode.dart';
import 'api_client.dart';
import 'interceptors/auth_interceptor.dart';

final apiMatriculaProvider = Provider<String>((ref) {
  return const String.fromEnvironment('API_MATRICULA', defaultValue: '');
});

final apiSessionTokenProvider = NotifierProvider<ApiSessionToken, String?>(
  ApiSessionToken.new,
);

class ApiSessionToken extends Notifier<String?> {
  @override
  String? build() => null;

  void setToken(String token) {
    state = token.trim();
  }

  void clear() {
    state = null;
  }
}

class SessionInvalidationDispatcher {
  Future<void> Function(String token)? _listener;

  VoidCallback attach(Future<void> Function(String token) listener) {
    _listener = listener;

    return () {
      if (identical(_listener, listener)) {
        _listener = null;
      }
    };
  }

  Future<void> notify(String token) async {
    final listener = _listener;

    if (listener != null) {
      await listener(token);
    }
  }
}

final apiSessionInvalidationDispatcherProvider =
    Provider<SessionInvalidationDispatcher>((ref) {
      return SessionInvalidationDispatcher();
    });

final apiClientProvider = Provider<Dio>((ref) {
  final dispatcher = ref.read(apiSessionInvalidationDispatcherProvider);

  final dio = ApiClient.create(
    getMatricula: () => ref.read(apiMatriculaProvider),
    getToken: () => ref.read(apiSessionTokenProvider),
    log: kDebugMode ? (message) => debugPrint(message) : null,
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (error, handler) async {
        try {
          final usedSession =
              error.requestOptions.extra[AuthInterceptor.usedSessionKey] ==
              true;

          // Las solicitudes con token explícito (restauración y logout)
          // gestionan su propio 401; no deben invalidar la sesión global.
          final explicitSession =
              error.requestOptions.extra[ApiAuth.explicitSessionKey] == true;

          final authorization =
              error.requestOptions.headers[ApiConfig.authorizationHeader];

          if (error.response?.statusCode == 401 &&
              usedSession &&
              !explicitSession &&
              authorization is String &&
              authorization.trim().isNotEmpty) {
            await dispatcher.notify(authorization.trim());
          }
        } catch (_) {
          if (kDebugMode) {
            debugPrint('[AUTH] Error durante la invalidación de sesión.');
          }
        } finally {
          handler.next(error);
        }
      },
    ),
  );

  ref.onDispose(() {
    dio.close(force: true);
  });

  return dio;
});
