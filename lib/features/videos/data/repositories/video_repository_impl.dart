import 'package:dio/dio.dart';

import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/video.dart';
import '../../domain/repositories/video_repository.dart';
import '../datasources/video_remote_data_source.dart';

class VideoRepositoryImpl implements VideoRepository {
  final VideoRemoteDataSource _remoteDataSource;

  VideoRepositoryImpl(this._remoteDataSource);

  @override
  Future<List<Video>> fetchVideos() async {
    try {
      return await _remoteDataSource.fetchVideos();
    } on DioException catch (error) {
      final failure = error.error;

      throw failure is ApiException ? failure : ApiErrorHandler.handle(error);
    }
  }
}
