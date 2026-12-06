import 'package:dio/dio.dart';

import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/login_request.dart';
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

  ApiException _mapError(DioException error) {
    final failure = error.error;

    if (failure is ApiException) {
      return failure;
    }

    return ApiErrorHandler.handle(error);
  }
}
