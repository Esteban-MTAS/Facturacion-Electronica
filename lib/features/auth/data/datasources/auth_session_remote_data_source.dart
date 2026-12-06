import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/network/api_auth_mode.dart';

/// Valida remotamente una sesión mediante `GET /auth/me`.
///
/// El contrato OpenAPI solo documenta `200 Datos del usuario` sin esquema,
/// por lo que el cuerpo no se interpreta: basta con el código 200.
class AuthSessionRemoteDataSource {
  final Dio _dio;

  AuthSessionRemoteDataSource(this._dio);

  /// Usa [token] de forma explícita y aislada: el token no se publica en el
  /// estado global mientras no haya sido validado.
  Future<void> validateSession({required String token}) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.me,
        options: ApiAuth.explicitSession(token),
      );

      if (response.statusCode != 200) {
        throw const ApiException(
          message: 'No fue posible verificar la sesión.',
          code: 'SESSION_VALIDATION_ERROR',
        );
      }
    } on DioException catch (error) {
      final failure = error.error;

      if (failure is ApiException) {
        throw failure;
      }

      throw ApiErrorHandler.handle(error);
    }
  }
}

/// Revoca remotamente un token mediante `POST /auth/logout`.
class AuthLogoutRemoteDataSource {
  final Dio _dio;

  AuthLogoutRemoteDataSource(this._dio);

  /// Revoca [token] de forma explícita. Un HTTP 401 se considera revocación
  /// confirmada, porque el servidor ya no acepta ese token.
  Future<void> logout({required String token}) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.logout,
        options: ApiAuth.explicitSession(token),
      );

      final statusCode = response.statusCode;

      if (statusCode == null || statusCode < 200 || statusCode >= 300) {
        throw const ApiException(
          message: 'No fue posible cerrar la sesión.',
          code: 'LOGOUT_ERROR',
        );
      }
    } on DioException catch (error) {
      final failure = error.error is ApiException
          ? error.error as ApiException
          : ApiErrorHandler.handle(error);

      if (failure.statusCode == 401) {
        return;
      }

      throw failure;
    }
  }
}
