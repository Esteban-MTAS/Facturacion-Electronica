import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'package:facturacion_electronica/features/videos/data/player/youtube_iframe_playback.dart';

void main() {
  // La reproducción real (WebView) se prueba en Android; aquí solo se
  // comprueba la traducción de los errores del IFrame Player API.
  test('cada error de YouTube tiene un mensaje en español', () {
    for (final error in YoutubeError.values) {
      expect(YoutubeIframePlayback.messageFor(error), isNotEmpty);
    }

    expect(
      YoutubeIframePlayback.messageFor(YoutubeError.notEmbeddable),
      contains('Puedes abrirlo en YouTube'),
    );
    expect(
      YoutubeIframePlayback.messageFor(YoutubeError.sameAsNotEmbeddable2),
      YoutubeIframePlayback.messageFor(YoutubeError.notEmbeddable),
    );
    expect(
      YoutubeIframePlayback.messageFor(YoutubeError.videoNotFound),
      contains('no está disponible'),
    );
  });
}
