import 'package:flutter/widgets.dart';

import '../domain/entities/video.dart';

enum VideoPlaybackStatus {
  /// El reproductor se está preparando.
  loading,

  /// Listo para reproducir (todavía no se ha iniciado).
  ready,
  playing,
  paused,
  buffering,
  ended,
  error,
}

class VideoPlaybackState {
  final VideoPlaybackStatus status;

  /// Mensaje para el usuario cuando [status] es [VideoPlaybackStatus.error].
  final String? errorMessage;

  const VideoPlaybackState(this.status, {this.errorMessage});

  static const loading = VideoPlaybackState(VideoPlaybackStatus.loading);

  bool get isPlaying =>
      status == VideoPlaybackStatus.playing ||
      status == VideoPlaybackStatus.buffering;

  bool get hasError => status == VideoPlaybackStatus.error;

  @override
  bool operator ==(Object other) =>
      other is VideoPlaybackState &&
      other.status == status &&
      other.errorMessage == errorMessage;

  @override
  int get hashCode => Object.hash(status, errorMessage);
}

/// Reproductor de un video, independiente de la tecnología.
///
/// La pantalla lo crea con `videoPlaybackFactoryProvider`, lo controla y lo
/// libera con [dispose]. Así las pruebas usan un doble sin WebView.
abstract interface class VideoPlayback {
  ValueNotifier<VideoPlaybackState> get state;

  /// Vista del reproductor.
  Widget buildView(BuildContext context);

  Future<void> play();

  Future<void> pause();

  /// Vuelve a cargar el video tras un error.
  Future<void> reload();

  /// Libera el reproductor. No se puede usar después.
  Future<void> dispose();
}

typedef VideoPlaybackFactory = VideoPlayback Function(Video video);

/// Garantiza que solo un reproductor suene a la vez.
///
/// Cuando un reproductor empieza a reproducir, el anterior se pausa.
class VideoPlaybackRegistry {
  VideoPlayback? _active;

  VideoPlayback? get active => _active;

  void activate(VideoPlayback playback) {
    final previous = _active;

    if (identical(previous, playback)) return;

    _active = playback;
    previous?.pause();
  }

  void release(VideoPlayback playback) {
    if (identical(_active, playback)) _active = null;
  }
}

/// Abre el video fuera de la aplicación (por ejemplo, en YouTube).
abstract interface class ExternalVideoLauncher {
  /// Devuelve `false` si no hay ninguna aplicación que pueda abrirlo.
  Future<bool> open(Uri url);
}
