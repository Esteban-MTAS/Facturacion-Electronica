import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';

import '../models/change_password_request.dart';
import '../models/login_request.dart';
import '../models/login_response.dart';
import '../models/password_reset_request.dart';
import '../models/password_reset_response.dart';
import '../models/register_request.dart';
import '../models/user_model.dart';

class AuthRemoteDataSource {
  final Dio _dio;

  AuthRemoteDataSource(this._dio);

  Future<UserModel> register(RegisterRequest request) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.register,
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    final data = _validateResponse(response, expectedStatus: 201);

    try {
      return UserModel.fromJson(data['usuario'] as Map<String, dynamic>);
    } on FormatException {
      throw _invalidResponse(response.statusCode);
    } on TypeError {
      throw _invalidResponse(response.statusCode);
    }
  }

  Future<LoginResponse> login(LoginRequest request) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.login,
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    final data = _validateResponse(response, expectedStatus: 200);

    try {
      final session = LoginResponse.fromJson(data);

      if (!session.isValid) {
        throw const ApiException(
          message: 'La sesión recibida no es válida.',
          code: 'INVALID_SESSION',
        );
      }

      return session;
    } on FormatException {
      throw _invalidResponse(response.statusCode);
    } on TypeError {
      throw _invalidResponse(response.statusCode);
    }
  }

  /// `POST /auth/reset` (auth: matrícula). Devuelve la clave temporal.
  Future<PasswordResetResponse> resetPassword(
    PasswordResetRequest request,
  ) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.resetPassword,
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    final data = _validateResponse(response, expectedStatus: 200);

    try {
      return PasswordResetResponse.fromJson(data);
    } on FormatException {
      throw _invalidResponse(response.statusCode);
    }
  }

  /// `POST /auth/cambiar-clave` (auth: token de sesión).
  ///
  /// Usa [token] de forma explícita: un HTTP 401 de este endpoint puede
  /// deberse a la contraseña actual o a la sesión, así que no debe invalidar
  /// la sesión global automáticamente; lo decide `AuthController`.
  ///
  /// El contrato documenta `200 Clave actualizada` sin esquema: solo se
  /// comprueba el código. Un cuerpo con `ok: false` ya lo rechaza
  /// `ApiErrorInterceptor`.
  Future<void> changePassword(
    ChangePasswordRequest request, {
    required String token,
  }) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.changePassword,
      data: request.toJson(),
      options: ApiAuth.explicitSession(token),
    );

    if (response.statusCode != 200) {
      throw _invalidResponse(response.statusCode);
    }
  }

  Map<String, dynamic> _validateResponse(
    Response<dynamic> response, {
    required int expectedStatus,
  }) {
    final data = response.data;

    if (response.statusCode != expectedStatus ||
        data is! Map<String, dynamic> ||
        data['ok'] != true) {
      throw _invalidResponse(response.statusCode);
    }

    return data;
  }

  ApiException _invalidResponse(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}
