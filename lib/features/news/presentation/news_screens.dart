import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/api_exception.dart';
import '../../../shared/formatting/app_date.dart';
import '../../../shared/media/device_services.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/soft_ui.dart';
import '../application/news_providers.dart';
import '../domain/news.dart';
import 'news_routes.dart';

/// Noticias de facturación electrónica (COM-001): lista con foto.
class NewsListScreen extends ConsumerWidget {
  const NewsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newsListControllerProvider);
    final controller = ref.read(newsListControllerProvider.notifier);

    Widget body;
    if (state.loading && state.noticias.isEmpty) {
      body = const LoadingView(mensaje: 'Cargando noticias...');
    } else if (state.failure != null && state.noticias.isEmpty) {
      body = ErrorView(
        mensaje: state.failure!.message,
        onReintentar: controller.refresh,
      );
    } else if (state.noticias.isEmpty) {
      body = const EmptyStateView(
        icono: Icons.newspaper_rounded,
        mensaje: 'No hay noticias por ahora.',
      );
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 500) controller.loadMore();
          return false;
        },
        child: RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.noticias.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              if (i == state.noticias.length) {
                if (state.loadingMore) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (state.failure != null) {
                  return Center(
                    child: TextButton(
                      onPressed: controller.loadMore,
                      child: Text('${state.failure!.message} Reintentar'),
                    ),
                  );
                }
                return const SizedBox(height: 8);
              }
              final item = state.noticias[i];
              return _NewsCard(
                item: item,
                onTap: () =>
                    context.push(NewsRoutes.detail(item.id), extra: item),
              );
            },
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Noticias')),
      body: body,
    );
  }
}

class _NewsCard extends StatelessWidget {
  final NewsItem item;
  final VoidCallback onTap;

  const _NewsCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.imagen != null)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _NetworkPicture(url: item.imagen!),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.fecha != null)
                    Text(
                      AppDate.short(item.fecha!),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(item.titulo, style: theme.textTheme.titleMedium),
                  if (item.descripcion.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.descripcion,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Detalle de una noticia con su contenido completo.
class NewsDetailScreen extends ConsumerWidget {
  final int newsId;
  final NewsItem? preview;

  const NewsDetailScreen({super.key, required this.newsId, this.preview});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(newsDetailProvider(newsId));
    final item = async.value ?? preview;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Noticia')),
      body: item == null
          ? async.when(
              loading: () => const LoadingView(mensaje: 'Cargando...'),
              error: (e, _) => ErrorView(
                mensaje: e is ApiException
                    ? e.message
                    : 'No se pudo cargar la noticia.',
                onReintentar: () => ref.invalidate(newsDetailProvider(newsId)),
              ),
              data: (_) => const SizedBox.shrink(),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (item.imagen != null)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: _NetworkPicture(url: item.imagen!),
                  ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.fecha != null)
                        Text(
                          AppDate.withTime(item.fecha!),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(item.titulo, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 16),
                      if (async.isLoading && item.contenido == null)
                        const LinearProgressIndicator()
                      else if (async.hasError && item.contenido == null)
                        Text(
                          'No se pudo cargar el texto completo.',
                          style: theme.textTheme.bodySmall,
                        ),
                      Text(
                        item.contenido ?? item.descripcion,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          height: 1.55,
                        ),
                      ),
                      if (item.url != null) ...[
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ref.read(urlOpenerProvider).open(item.url!),
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Leer en la fuente'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _NetworkPicture extends StatelessWidget {
  final String url;

  const _NetworkPicture({required this.url});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Image.network(
      url,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : ColoredBox(color: color),
      errorBuilder: (_, _, _) => ColoredBox(
        color: color,
        child: const Icon(Icons.image_not_supported_outlined),
      ),
    );
  }
}
