import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../data/news_repository_impl.dart';
import '../domain/news.dart';

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  return NewsRepositoryImpl(ref.watch(apiClientProvider));
});

class NewsListState {
  final List<NewsItem> noticias;
  final int total;
  final int page;
  final bool loading;
  final bool loadingMore;
  final ApiException? failure;

  const NewsListState({
    this.noticias = const [],
    this.total = 0,
    this.page = 0,
    this.loading = false,
    this.loadingMore = false,
    this.failure,
  });

  bool get hasMore => noticias.length < total;
}

/// Lista de noticias con carga por páginas (COM-001).
final newsListControllerProvider =
    NotifierProvider.autoDispose<NewsListController, NewsListState>(
      NewsListController.new,
    );

class NewsListController extends Notifier<NewsListState> {
  static const perPage = 10;

  @override
  NewsListState build() {
    Future.microtask(() {
      if (ref.mounted) refresh();
    });
    return const NewsListState(loading: true);
  }

  Future<void> refresh() async {
    state = NewsListState(
      noticias: state.noticias,
      total: state.total,
      page: state.page,
      loading: true,
    );
    try {
      final page = await ref
          .read(newsRepositoryProvider)
          .fetchPage(page: 1, perPage: perPage);
      if (!ref.mounted) return;
      state = NewsListState(
        noticias: page.noticias,
        total: page.total,
        page: 1,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = NewsListState(
        noticias: state.noticias,
        total: state.total,
        page: state.page,
        failure: e,
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final current = state;
    state = NewsListState(
      noticias: current.noticias,
      total: current.total,
      page: current.page,
      loadingMore: true,
    );
    try {
      final next = current.page + 1;
      final page = await ref
          .read(newsRepositoryProvider)
          .fetchPage(page: next, perPage: perPage);
      if (!ref.mounted) return;
      final known = {for (final n in current.noticias) n.id};
      state = NewsListState(
        noticias: [
          ...current.noticias,
          for (final n in page.noticias)
            if (!known.contains(n.id)) n,
        ],
        total: page.noticias.isEmpty ? current.noticias.length : page.total,
        page: next,
      );
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      state = NewsListState(
        noticias: current.noticias,
        total: current.total,
        page: current.page,
        failure: e,
      );
    }
  }
}

final newsDetailProvider = FutureProvider.autoDispose.family<NewsItem, int>(
  (ref, id) => ref.read(newsRepositoryProvider).fetchDetail(id),
);
