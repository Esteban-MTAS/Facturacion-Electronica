import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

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

final apiClientProvider = Provider<Dio>((ref) {
  final dio = ApiClient.create(
    getMatricula: () => ref.read(apiMatriculaProvider),
    getToken: () => ref.read(apiSessionTokenProvider),
    log: kDebugMode ? (message) => debugPrint(message) : null,
  );

  ref.onDispose(() {
    dio.close(force: true);
  });

  return dio;
});
