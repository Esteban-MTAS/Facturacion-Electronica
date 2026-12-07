// Dobles de prueba del módulo de videos (COM-002).
//
// Ninguno realiza llamadas reales: el repositorio devuelve datos en memoria
// y el reproductor no crea un WebView.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/videos/application/video_playback.dart';
import 'package:facturacion_electronica/features/videos/application/video_providers.dart';
import 'package:facturacion_electronica/features/videos/domain/entities/video.dart';
import 'package:facturacion_electronica/features/videos/domain/repositories/video_repository.dart';

Video fakeVideo(int n, {Uri? miniatura, bool withUrl = true}) {
  final codigo = 'abcdefghij$n'.substring(0, 11);

  return Video(
    id: 'video-$n',
    nombre: 'Video de prueba $n',
    codigoYoutube: codigo,
    url: withUrl ? Uri.parse('https://www.youtube.com/watch?v=$codigo') : null,
    miniatura: miniatura,
  );
}

class FakeVideoRepository implements VideoRepository {
  List<Video> videos;
  ApiException? failure;

  /// Si existe, cada solicitud espera a que se complete.
  Completer<void>? gate;

  int calls = 0;

  FakeVideoRepository({List<Video>? videos})
    : videos = videos ?? [fakeVideo(1), fakeVideo(2)];

  @override
  Future<List<Video>> fetchVideos() async {
    calls++;

    final pending = gate;
    if (pending != null) await pending.future;

    final error = failure;
    if (error != null) throw error;

    return List.unmodifiable(videos);
  }
}

class FakeVideoPlayback implements VideoPlayback {
  final Video video;

  @override
  final ValueNotifier<VideoPlaybackState> state = ValueNotifier(
    VideoPlaybackState.loading,
  );

  int playCalls = 0;
  int pauseCalls = 0;
  int reloadCalls = 0;
  bool disposed = false;

  FakeVideoPlayback(this.video);

  void emit(VideoPlaybackStatus status, {String? errorMessage}) {
    state.value = VideoPlaybackState(status, errorMessage: errorMessage);
  }

  @override
  Widget buildView(BuildContext context) {
    return ColoredBox(
      key: ValueKey('fake-player-${video.id}'),
      color: Colors.black,
    );
  }

  @override
  Future<void> play() async {
    playCalls++;
    emit(VideoPlaybackStatus.playing);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    if (!state.value.hasError) emit(VideoPlaybackStatus.paused);
  }

  @override
  Future<void> reload() async {
    reloadCalls++;
    emit(VideoPlaybackStatus.loading);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class FakeExternalVideoLauncher implements ExternalVideoLauncher {
  bool result = true;
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri url) async {
    opened.add(url);
    return result;
  }
}

/// Dobles conectados a los providers del módulo.
class VideoTestDoubles {
  final repository = FakeVideoRepository();
  final launcher = FakeExternalVideoLauncher();
  final playbacks = <FakeVideoPlayback>[];

  FakeVideoPlayback get lastPlayback => playbacks.last;

  List<Override> get overrides => [
    videoRepositoryProvider.overrideWithValue(repository),
    externalVideoLauncherProvider.overrideWithValue(launcher),
    videoPlaybackFactoryProvider.overrideWithValue((video) {
      final playback = FakeVideoPlayback(video);
      playbacks.add(playback);
      return playback;
    }),
  ];
}
