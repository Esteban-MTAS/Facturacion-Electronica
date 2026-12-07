import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../domain/entities/video.dart';
import 'video_providers.dart';

/// Estado del catálogo de videos.
class VideoCatalogState {
  final List<Video> videos;

  /// Hay una solicitud en curso (carga inicial, reintento o actualización).
  final bool loading;

  /// El catálogo se obtuvo al menos una vez; [videos] es válido.
  final bool loaded;

  /// Error de la última solicitud. Con [loaded] los videos anteriores se
  /// conservan y el error se muestra como aviso.
  final ApiException? failure;

  const VideoCatalogState({
    this.videos = const [],
    this.loading = false,
    this.loaded = false,
    this.failure,
  });

  bool get isEmpty => loaded && videos.isEmpty;

  Video? findById(String id) {
    for (final video in videos) {
      if (video.id == id) return video;
    }

    return null;
  }

  VideoCatalogState copyWith({
    List<Video>? videos,
    bool? loading,
    bool? loaded,
    ApiException? failure,
    bool clearFailure = false,
  }) {
    return VideoCatalogState(
      videos: videos ?? this.videos,
      loading: loading ?? this.loading,
      loaded: loaded ?? this.loaded,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }
}

/// Catálogo de `GET /videos`.
///
/// - Se carga una sola vez al usarse y se conserva mientras la aplicación
///   está abierta: volver a la pantalla no repite la solicitud.
/// - [load] reutiliza la solicitud en curso, así que los toques repetidos en
///   «Reintentar» o «Actualizar» no generan solicitudes duplicadas.
/// - No hay reintentos automáticos. Tras un HTTP 429 el cliente compartido
///   bloquea las solicitudes hasta que vence `Retry-After`.
final videoCatalogProvider =
    NotifierProvider<VideoCatalogController, VideoCatalogState>(
      VideoCatalogController.new,
    );

class VideoCatalogController extends Notifier<VideoCatalogState> {
  Future<void>? _inFlight;

  @override
  VideoCatalogState build() {
    // Riverpod no permite modificar el estado durante la construcción: la
    // carga inicial empieza en la siguiente microtarea.
    Future.microtask(() {
      if (ref.mounted) load();
    });

    return const VideoCatalogState(loading: true);
  }

  /// Carga o actualiza el catálogo (también sirve para reintentar).
  Future<void> load() {
    return _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  }

  Future<void> _fetch() async {
    state = state.copyWith(loading: true, clearFailure: true);

    ApiException failure;

    try {
      final videos = await ref.read(videoRepositoryProvider).fetchVideos();

      if (!ref.mounted) return;

      state = VideoCatalogState(videos: videos, loaded: true);
      return;
    } on ApiException catch (error) {
      failure = error;
    } catch (_) {
      failure = const ApiException(
        message: 'No se pudieron cargar los videos.',
        code: 'UNKNOWN',
      );
    }

    if (!ref.mounted) return;

    state = state.copyWith(loading: false, failure: failure);
  }
}
