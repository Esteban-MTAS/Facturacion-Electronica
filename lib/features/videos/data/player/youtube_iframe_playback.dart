import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../application/video_playback.dart';
import '../../domain/entities/video.dart';

/// Reproductor de YouTube con el IFrame Player API oficial dentro de un
/// WebView (`youtube_player_iframe`).
///
/// - Usa el modo de privacidad mejorada (`youtube-nocookie.com`).
/// - El WebView no recibe la matrícula ni el token: solo el código del video.
/// - Si el reproductor no responde en [readyTimeout] (sin conexión, WebView
///   bloqueado…), se informa un error que el usuario puede reintentar.
class YoutubeIframePlayback implements VideoPlayback {
  static const readyTimeout = Duration(seconds: 25);

  final Video video;

  @override
  final ValueNotifier<VideoPlaybackState> state = ValueNotifier(
    VideoPlaybackState.loading,
  );

  /// Cambia en cada [reload] para que la vista cree un WebView nuevo.
  final ValueNotifier<int> _generation = ValueNotifier(0);

  late YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  Timer? _readyTimer;
  bool _disposed = false;

  YoutubeIframePlayback(this.video) {
    _start();
  }

  void _start() {
    _controller = YoutubePlayerController.fromVideoId(
      videoId: video.codigoYoutube,
      // El usuario eligió el video en el catálogo: empieza a reproducirse.
      autoPlay: true,
      params: const YoutubePlayerParams(
        showFullscreenButton: false,
        strictRelatedVideos: true,
        interfaceLanguage: 'es',
        captionLanguage: 'es',
      ),
    );

    _subscription = _controller.stream.listen(_onValue);

    _readyTimer = Timer(readyTimeout, () {
      if (state.value.status == VideoPlaybackStatus.loading) {
        _setState(
          const VideoPlaybackState(
            VideoPlaybackStatus.error,
            errorMessage:
                'El reproductor no respondió. Revisa tu conexión e '
                'inténtalo de nuevo.',
          ),
        );
      }
    });
  }

  void _onValue(YoutubePlayerValue value) {
    if (value.hasError) {
      _readyTimer?.cancel();
      _setState(
        VideoPlaybackState(
          VideoPlaybackStatus.error,
          errorMessage: messageFor(value.error),
        ),
      );
      return;
    }

    final status = switch (value.playerState) {
      PlayerState.unknown => VideoPlaybackStatus.loading,
      PlayerState.unStarted || PlayerState.cued => VideoPlaybackStatus.ready,
      PlayerState.playing => VideoPlaybackStatus.playing,
      PlayerState.paused => VideoPlaybackStatus.paused,
      PlayerState.buffering => VideoPlaybackStatus.buffering,
      PlayerState.ended => VideoPlaybackStatus.ended,
    };

    if (status != VideoPlaybackStatus.loading) _readyTimer?.cancel();

    // Un error solo se sustituye al recargar.
    if (state.value.hasError) return;

    _setState(VideoPlaybackState(status));
  }

  void _setState(VideoPlaybackState value) {
    if (!_disposed) state.value = value;
  }

  /// Mensaje para cada error del IFrame Player API.
  static String messageFor(YoutubeError error) {
    return switch (error) {
      YoutubeError.invalidParam => 'El identificador del video no es válido.',
      YoutubeError.html5Error =>
        'Este dispositivo no puede reproducir el video.',
      YoutubeError.videoNotFound || YoutubeError.cannotFindVideo =>
        'El video no está disponible: pudo ser eliminado o es privado.',
      YoutubeError.notEmbeddable ||
      YoutubeError.sameAsNotEmbeddable ||
      YoutubeError.sameAsNotEmbeddable2 =>
        // YouTube también devuelve estos códigos para videos inexistentes
        // (comprobado en Android): el mensaje no culpa al propietario.
        'YouTube no permite reproducir este video dentro de la aplicación. '
            'Puedes abrirlo en YouTube.',
      YoutubeError.none ||
      YoutubeError.unknown => 'No se pudo reproducir el video.',
    };
  }

  @override
  Widget buildView(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _generation,
      builder: (context, generation, _) => YoutubePlayer(
        key: ValueKey('youtube-${video.codigoYoutube}-$generation'),
        controller: _controller,
        aspectRatio: 16 / 9,
        backgroundColor: Colors.black,
        // Sin pantalla completa automática al girar: evita dejar bloqueada
        // la orientación al salir de la pantalla.
        autoFullScreen: false,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_disposed || state.value.hasError) return;
    await _controller.playVideo();
  }

  @override
  Future<void> pause() async {
    if (_disposed || state.value.hasError) return;
    await _controller.pauseVideo();
  }

  @override
  Future<void> reload() async {
    if (_disposed) return;

    final previous = _detach();

    // El reproductor nuevo se crea de inmediato (la vista muestra la carga)
    // y el anterior se libera en paralelo.
    _start();
    _generation.value++;
    state.value = VideoPlaybackState.loading;

    await previous;
  }

  /// Desconecta el controlador actual y devuelve su liberación.
  Future<void> _detach() {
    _readyTimer?.cancel();
    final subscription = _subscription;
    _subscription = null;
    final controller = _controller;

    return () async {
      await subscription?.cancel();

      try {
        await controller.close();
      } catch (_) {
        // El WebView pudo cerrarse antes; no hay nada más que liberar.
      }
    }();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;

    final release = _detach();
    state.dispose();
    _generation.dispose();
    await release;
  }
}

/// Abre la página del video en la aplicación de YouTube o en el navegador.
class UrlLauncherVideoLauncher implements ExternalVideoLauncher {
  const UrlLauncherVideoLauncher();

  @override
  Future<bool> open(Uri url) async {
    if (url.scheme != 'https') return false;

    try {
      return await url_launcher.launchUrl(
        url,
        mode: url_launcher.LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
