import 'package:dio/dio.dart';

import '../config/api_config.dart';
import 'interceptors/api_error_interceptor.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/logging_interceptor.dart';

abstract final class ApiClient {
  static Dio create({
    required String Function() getMatricula,
    required String? Function() getToken,
    void Function(String)? log,
  }) {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        sendTimeout: ApiConfig.sendTimeout,
        responseType: ResponseType.json,
        followRedirects: false,
        receiveDataWhenStatusError: true,
        headers: {'Accept': 'application/json'},
      ),
    );

    dio.interceptors.addAll([
      AuthInterceptor(getMatricula: getMatricula, getToken: getToken),
      ApiErrorInterceptor(),
      if (log != null) SafeLoggingInterceptor(log: log),
    ]);

    return dio;
  }
}
