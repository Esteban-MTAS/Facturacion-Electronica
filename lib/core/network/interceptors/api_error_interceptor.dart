import 'package:dio/dio.dart';

import '../../errors/api_exception.dart';
import '../../errors/api_error_handler.dart';

class ApiErrorInterceptor extends Interceptor {
  DateTime? _blockedUntil;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final blockedUntil = _blockedUntil;
    final now = DateTime.now();

    if (blockedUntil != null && blockedUntil.isAfter(now)) {
      final remaining = (blockedUntil.difference(now).inMilliseconds / 1000)
          .ceil();

      final failure = ApiException(
        message: 'Espera $remaining segundos antes de reintentar.',
        code: 'RATE_LIMIT',
        statusCode: 429,
        retryAfter: remaining,
      );

      handler.reject(
        DioException(
          requestOptions: options,
          error: failure,
          message: failure.message,
        ),
      );

      return;
    }

    _blockedUntil = null;

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final data = response.data;

    if (data is Map && data['ok'] == false) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
        ),
        true,
      );

      return;
    }

    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.error is ApiException) {
      handler.next(err);
      return;
    }

    final failure = ApiErrorHandler.handle(err);

    if (failure.isRateLimited) {
      final until = DateTime.now().add(
        Duration(seconds: failure.retryAfter ?? 60),
      );

      if (_blockedUntil == null || until.isAfter(_blockedUntil!)) {
        _blockedUntil = until;
      }
    }

    handler.next(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: failure,
        message: failure.message,
      ),
    );
  }
}
