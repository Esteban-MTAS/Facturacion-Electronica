import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/video_catalog_controller.dart';
import '../../application/video_playback.dart';
import '../../application/video_providers.dart';
import '../../domain/entities/video.dart';
import '../video_routes.dart';

/// Reproducción de un video del catálogo.
///
/// El video se busca por `id` en el catálogo ya cargado; si se abre la ruta
/// directamente, el catálogo se carga primero.
class VideoPlayerScreen extends ConsumerWidget {
  final String videoId;

  const VideoPlayerScreen({super.key, required this.videoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(videoCatalogProvider);
    final video = catalog.findById(videoId);

    final Widget body;

    if (video != null) {
      body = _VideoPlayerView(key: ValueKey(video.id), video: video);
    } else if (!catalog.loaded && catalog.failure == null) {
      body = const LoadingView(mensaje: 'Cargando video…');
    } else if (!catalog.loaded) {
      body = ErrorView(
        mensaje: catalog.failure!.message,
        onReintentar: ref.read(videoCatalogProvider.notifier).load,
      );
    } else {
      body = EmptyStateView(
        icono: Icons.videocam_off_outlined,
        mensaje: 'Este video ya no está disponible.',
        textoAccion: 'Ver videos',
        onAccion: () =>
            context.canPop() ? context.pop() : context.go(VideoRoutes.catalog),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(video?.nombre ?? 'Video', overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(child: body),
    );
  }
}

class _VideoPlayerView extends ConsumerStatefulWidget {
  final Video video;

  const _VideoPlayerView({super.key, required this.video});

  @override
  ConsumerState<_VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends ConsumerState<_VideoPlayerView> {
  late final VideoPlayback _playback;
  late final VideoPlaybackRegistry _registry;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();

    _registry = ref.read(videoPlaybackRegistryProvider);
    _playback = ref.read(videoPlaybackFactoryProvider)(widget.video);
    _playback.state.addListener(_onPlaybackChanged);

    // En segundo plano el video se pausa; al volver, el usuario decide si
    // continúa.
    _lifecycle = AppLifecycleListener(onHide: _playback.pause);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Otra pantalla quedó encima (por ejemplo, una ruta nueva): se pausa.
    final route = ModalRoute.of(context);

    if (route != null && !route.isCurrent) {
      _playback.pause();
    }
  }

  void _onPlaybackChanged() {
    if (_playback.state.value.isPlaying) {
      _registry.activate(_playback);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _playback.state.removeListener(_onPlaybackChanged);
    _registry.release(_playback);
    _playback.dispose();
    super.dispose();
  }

  Future<void> _openExternally() async {
    final url = widget.video.url;

    if (url == null) return;

    await _playback.pause();

    final opened = await ref.read(externalVideoLauncherProvider).open(url);

    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el video.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        // En horizontal el reproductor no ocupa más del 70 % del alto.
        final maxWidth = math.min(
          math.min(constraints.maxWidth, 960.0),
          constraints.maxHeight * 0.7 * 16 / 9,
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: ValueListenableBuilder<VideoPlaybackState>(
                valueListenable: _playback.state,
                builder: (context, playback, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sin esquinas redondeadas: el WebView (vista nativa)
                    // no respeta el recorte y el video saldría distinto del
                    // panel de error.
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: playback.hasError
                          ? _PlaybackError(
                              message:
                                  playback.errorMessage ??
                                  'No se pudo reproducir el video.',
                              onRetry: _playback.reload,
                              onOpenExternally: widget.video.url == null
                                  ? null
                                  : _openExternally,
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                _playback.buildView(context),
                                if (playback.status ==
                                    VideoPlaybackStatus.loading)
                                  const ColoredBox(
                                    color: Colors.black,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            widget.video.nombre,
                            style: textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _statusLabel(playback.status),
                            style: textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (!playback.hasError)
                            FilledButton.icon(
                              onPressed:
                                  playback.status == VideoPlaybackStatus.loading
                                  ? null
                                  : playback.isPlaying
                                  ? _playback.pause
                                  : _playback.play,
                              icon: Icon(
                                playback.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(
                                playback.isPlaying ? 'Pausar' : 'Reproducir',
                              ),
                            ),
                          if (widget.video.url != null &&
                              !playback.hasError) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _openExternally,
                              icon: const Icon(Icons.open_in_new_rounded),
                              label: const Text('Abrir en YouTube'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static String _statusLabel(VideoPlaybackStatus status) {
    return switch (status) {
      VideoPlaybackStatus.loading => 'Cargando el reproductor…',
      VideoPlaybackStatus.ready => 'Listo para reproducir',
      VideoPlaybackStatus.playing => 'Reproduciendo',
      VideoPlaybackStatus.paused => 'En pausa',
      VideoPlaybackStatus.buffering => 'Cargando…',
      VideoPlaybackStatus.ended => 'Reproducción finalizada',
      VideoPlaybackStatus.error => 'Error de reproducción',
    };
  }
}

class _PlaybackError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onOpenExternally;

  const _PlaybackError({
    required this.message,
    required this.onRetry,
    required this.onOpenExternally,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.white,
                size: 36,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      // Sin el relieve del tema: van sobre el fondo negro del video.
                      backgroundBuilder: (context, states, child) => child!,
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Reintentar'),
                  ),
                  if (onOpenExternally != null)
                    OutlinedButton.icon(
                      onPressed: onOpenExternally,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        // Sin el relieve del tema: van sobre el fondo negro del video.
                        backgroundBuilder: (context, states, child) => child!,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Abrir en YouTube'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
