import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../../domain/entities/video.dart';
import '../models/video_model.dart';

class VideoRemoteDataSource {
  final Dio _dio;

  VideoRemoteDataSource(this._dio);

  /// `GET /videos` (auth: matrícula). Sin parámetros ni paginación.
  Future<List<Video>> fetchVideos() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.videos,
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    if (response.statusCode != 200) {
      throw _invalidResponse(response.statusCode);
    }

    try {
      return VideoModel.listFromResponse(response.data);
    } on FormatException {
      throw _invalidResponse(response.statusCode);
    }
  }

  ApiException _invalidResponse(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}
