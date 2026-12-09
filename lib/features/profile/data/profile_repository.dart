import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../../auth/data/models/user_model.dart';
import '../../auth/domain/entities/auth_user.dart';

/// Perfil del usuario (PER-001). Auth: token de sesión. Lanza
/// `ApiException`.
abstract interface class ProfileRepository {
  /// `GET /auth/me`.
  Future<AuthUser> fetchMe();

  /// `POST /auth/me/foto` (multipart, campo `foto`). Devuelve `foto_url`.
  Future<String> uploadPhoto({
    required List<int> bytes,
    required String filename,
  });

  /// `DELETE /auth/me/foto`.
  Future<void> deletePhoto();
}

class ProfileRepositoryImpl implements ProfileRepository {
  final Dio _dio;

  ProfileRepositoryImpl(this._dio);

  @override
  Future<AuthUser> fetchMe() => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.me,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    final data = ApiResponse.requireOk(response);
    // El contrato no documenta el esquema: se acepta `usuario` o el usuario
    // en la raíz.
    final usuario = data['usuario'] is Map<String, dynamic>
        ? data['usuario'] as Map<String, dynamic>
        : data;
    return ApiResponse.parse(
      response.statusCode,
      () => UserModel.fromJson(usuario),
    );
  });

  @override
  Future<String> uploadPhoto({
    required List<int> bytes,
    required String filename,
  }) => guardApi(() async {
    final lower = filename.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    final response = await _dio.post<dynamic>(
      ApiEndpoints.profilePhoto,
      data: FormData.fromMap({
        'foto': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType.parse(mime),
        ),
      }),
      options: ApiAuth.options(ApiAuthMode.session),
    );
    final data = ApiResponse.requireOk(response, statuses: const [200, 201]);
    return ApiResponse.parse(
      response.statusCode,
      () => JsonRead.requiredText(data, 'foto_url'),
    );
  });

  @override
  Future<void> deletePhoto() => guardApi(() async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.profilePhoto,
      options: ApiAuth.options(ApiAuthMode.session),
    );
    ApiResponse.requireOk(response);
  });
}
