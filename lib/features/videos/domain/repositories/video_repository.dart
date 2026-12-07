import '../entities/video.dart';

abstract interface class VideoRepository {
  /// Catálogo de videos (`GET /videos`, auth: matrícula).
  ///
  /// Lanza `ApiException` ante errores de red, HTTP o respuestas inválidas.
  Future<List<Video>> fetchVideos();
}
