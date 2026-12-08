import 'package:flutter/material.dart';

import '../../../../app/app_theme.dart';

/// Miniatura 16:9 de un video con indicador de reproducción.
///
/// - La imagen se decodifica al tamaño mostrado (`cacheWidth`) para no
///   ocupar memoria con la resolución original.
/// - Mientras carga se muestra un fondo neutro; si falta o falla, un
///   marcador «Miniatura no disponible».
/// - La descarga es una petición pública sin cabeceras de la API: la
///   matrícula y el token nunca se envían al servidor de imágenes.
class VideoThumbnail extends StatelessWidget {
  final Uri? url;

  const VideoThumbnail({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pixelRatio = MediaQuery.devicePixelRatioOf(context);
          final cacheWidth = constraints.maxWidth.isFinite
              ? (constraints.maxWidth * pixelRatio).round()
              : null;

          final image = url;

          return Stack(
            fit: StackFit.expand,
            children: [
              if (image == null)
                const _ThumbnailPlaceholder()
              else
                Image.network(
                  image.toString(),
                  fit: BoxFit.cover,
                  cacheWidth: cacheWidth,
                  gaplessPlayback: true,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : ColoredBox(color: AppPalette.of(context).field),
                  errorBuilder: (context, error, stackTrace) =>
                      const _ThumbnailPlaceholder(),
                ),
              const Center(child: _PlayBadge()),
            ],
          );
        },
      ),
    );
  }
}

class _ThumbnailPlaceholder extends StatelessWidget {
  const _ThumbnailPlaceholder();

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;

    return ColoredBox(
      key: const ValueKey('video-thumbnail-placeholder'),
      color: AppPalette.of(context).field,
      child: Align(
        alignment: const Alignment(0, 0.75),
        child: Text(
          'Miniatura no disponible',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: outline),
        ),
      ),
    );
  }
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
      child: Padding(
        padding: EdgeInsets.all(10),
        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
      ),
    );
  }
}
