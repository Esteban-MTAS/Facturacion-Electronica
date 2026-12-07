import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/video_catalog_controller.dart';
import '../../domain/entities/video.dart';
import '../video_routes.dart';
import '../widgets/video_card.dart';

/// Catálogo de videos de facturación electrónica (`GET /videos`).
class VideosScreen extends ConsumerWidget {
  const VideosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(videoCatalogProvider);
    final controller = ref.read(videoCatalogProvider.notifier);

    // Si la actualización falla con videos ya cargados, se conservan y el
    // error se muestra como aviso.
    ref.listen(videoCatalogProvider, (previous, next) {
      final failure = next.failure;

      if (failure != null && next.loaded && previous?.failure != failure) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(failure.message)));
      }
    });

    final Widget body;

    if (!catalog.loaded) {
      final failure = catalog.failure;

      body = catalog.loading || failure == null
          ? const LoadingView(mensaje: 'Cargando videos…')
          : ErrorView(mensaje: failure.message, onReintentar: controller.load);
    } else {
      body = RefreshIndicator(
        onRefresh: controller.load,
        child: catalog.isEmpty
            ? const _EmptyCatalog()
            : _VideoGrid(
                videos: catalog.videos,
                onOpen: (video) => context.push(VideoRoutes.player(video.id)),
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Videos'),
        actions: [
          if (catalog.loaded)
            IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: catalog.loading ? null : controller.load,
            ),
        ],
      ),
      body: SafeArea(child: body),
    );
  }
}

/// Estado vacío desplazable, para poder actualizar deslizando hacia abajo.
class _EmptyCatalog extends ConsumerWidget {
  const _EmptyCatalog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: EmptyStateView(
            icono: Icons.video_library_outlined,
            mensaje: 'No hay videos disponibles por ahora.',
            textoAccion: 'Actualizar',
            onAccion: ref.read(videoCatalogProvider.notifier).load,
          ),
        ),
      ),
    );
  }
}

class _VideoGrid extends StatelessWidget {
  static const _padding = 16.0;
  static const _spacing = 16.0;

  /// Ancho de referencia de cada tarjeta: 1 columna en teléfonos, 2 o 3 en
  /// tabletas y en horizontal.
  static const _targetTileWidth = 420.0;

  final List<Video> videos;
  final ValueChanged<Video> onOpen;

  const _VideoGrid({required this.videos, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final titleStyle = Theme.of(context).textTheme.titleSmall;
    final lineHeight =
        (titleStyle?.fontSize ?? 14) * (titleStyle?.height ?? 1.45);

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - _padding * 2;
        final columns = (available / _targetTileWidth).ceil().clamp(1, 3);
        final tileWidth = (available - _spacing * (columns - 1)) / columns;

        // Miniatura 16:9 + dos líneas de título (con el tamaño de texto del
        // sistema) + márgenes.
        final tileHeight =
            tileWidth * 9 / 16 + textScaler.scale(lineHeight * 2) + 34;

        return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(_padding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _spacing,
            crossAxisSpacing: _spacing,
            mainAxisExtent: tileHeight,
          ),
          itemCount: videos.length,
          itemBuilder: (context, index) {
            final video = videos[index];

            return VideoCard(
              key: ValueKey('video-${video.id}'),
              video: video,
              onTap: () => onOpen(video),
            );
          },
        );
      },
    );
  }
}
