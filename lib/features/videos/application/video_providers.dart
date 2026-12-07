import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../data/datasources/video_remote_data_source.dart';
import '../data/player/youtube_iframe_playback.dart';
import '../data/repositories/video_repository_impl.dart';
import '../domain/repositories/video_repository.dart';
import 'video_playback.dart';

final videoRemoteDataSourceProvider = Provider<VideoRemoteDataSource>((ref) {
  return VideoRemoteDataSource(ref.watch(apiClientProvider));
});

final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  return VideoRepositoryImpl(ref.watch(videoRemoteDataSourceProvider));
});

/// Crea el reproductor de cada video. Las pruebas lo sustituyen por un doble.
final videoPlaybackFactoryProvider = Provider<VideoPlaybackFactory>((ref) {
  return YoutubeIframePlayback.new;
});

final videoPlaybackRegistryProvider = Provider<VideoPlaybackRegistry>((ref) {
  return VideoPlaybackRegistry();
});

final externalVideoLauncherProvider = Provider<ExternalVideoLauncher>((ref) {
  return const UrlLauncherVideoLauncher();
});
