import 'package:dio/dio.dart';

import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/password_reset.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/change_password_request.dart';
import '../models/login_request.dart';
import '../models/password_reset_request.dart';
import '../models/register_request.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remoteDataSource;

  AuthRepositoryImpl(this._remoteDataSource);

  @override
  Future<AuthUser> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
  }) async {
    try {
      return await _remoteDataSource.register(
        RegisterRequest(
          correo: correo,
          nombre: nombre,
          apellido: apellido,
          clave: clave,
        ),
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<AuthSession> login({
    required String correo,
    required String clave,
  }) async {
    try {
      return await _remoteDataSource.login(
        LoginRequest(correo: correo, clave: clave),
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<PasswordReset> resetPassword({required String correo}) async {
    try {
      return await _remoteDataSource.resetPassword(
        PasswordResetRequest(correo: correo),
      );
    } on DioException catch (error) {
      final failure = _mapError(error);

      // Contrato: 404 «Correo no registrado». Si el servidor no envía un
      // mensaje propio (`error`), se sustituye el genérico de
      // `ApiErrorHandler` («Recurso no encontrado.»).
      if (failure.statusCode == 404 &&
          failure.code == null &&
          failure.message == ApiErrorHandler.notFoundMessage) {
        throw const ApiException(
          message: 'No hay ninguna cuenta registrada con ese correo.',
          code: 'NOT_FOUND',
          statusCode: 404,
        );
      }

      throw failure;
    }
  }

  @override
  Future<void> changePassword({
    required String token,
    required String nueva,
    String? actual,
  }) async {
    try {
      await _remoteDataSource.changePassword(
        ChangePasswordRequest(nueva: nueva, actual: actual),
        token: token,
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  ApiException _mapError(DioException error) {
    final failure = error.error;

    if (failure is ApiException) {
      return failure;
    }

    return ApiErrorHandler.handle(error);
  }
}
