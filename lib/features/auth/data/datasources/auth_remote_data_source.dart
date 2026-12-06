import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';

import '../models/login_request.dart';
import '../models/login_response.dart';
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
