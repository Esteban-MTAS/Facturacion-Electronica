import 'package:dio/dio.dart';

class SafeLoggingInterceptor extends Interceptor {
  final void Function(String) log;

  SafeLoggingInterceptor({required this.log});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    log('[HTTP] Solicitud: ${options.method}');

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    log(
      '[HTTP] Respuesta: '
      '${response.requestOptions.method} '
      '${response.statusCode}',
    );

    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final status = err.response?.statusCode;

    log(
      '[HTTP] Error: '
      '${err.requestOptions.method} '
      '${status ?? "Sin respuesta HTTP"}',
    );

    handler.next(err);
  }
}
