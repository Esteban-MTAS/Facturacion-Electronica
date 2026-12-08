import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../data/datasources/invoice_history_remote_data_source.dart';
import '../data/repositories/invoice_history_repository_impl.dart';
import '../domain/entities/invoice_record.dart';
import '../domain/repositories/invoice_history_repository.dart';

final invoiceHistoryRepositoryProvider = Provider<InvoiceHistoryRepository>((
  ref,
) {
  return InvoiceHistoryRepositoryImpl(
    InvoiceHistoryRemoteDataSource(ref.watch(apiClientProvider)),
  );
});

class InvoiceListState {
  final List<InvoiceRecord> facturas;
  final int total;
  final int page;
  final bool loading;
  final bool loadingMore;
  final ApiException? failure;

  const InvoiceListState({
    this.facturas = const [],
    this.total = 0,
    this.page = 0,
    this.loading = false,
    this.loadingMore = false,
    this.failure,
  });

  bool get hasMore => facturas.length < total;

  InvoiceListState copyWith({
    List<InvoiceRecord>? facturas,
    int? total,
    int? page,
    bool? loading,
    bool? loadingMore,
    ApiException? failure,
    bool clearFailure = false,
  }) {
    return InvoiceListState(
      facturas: facturas ?? this.facturas,
      total: total ?? this.total,
      page: page ?? this.page,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }
}

/// «Mis facturas» paginada (HIS-001): 20 por página; [loadMore] pide la
/// siguiente al llegar al final de la lista. Sin reintentos automáticos.
final invoiceListControllerProvider =
    NotifierProvider<InvoiceListController, InvoiceListState>(
      InvoiceListController.new,
    );

class InvoiceListController extends Notifier<InvoiceListState> {
  static const perPage = 20;

  @override
  InvoiceListState build() {
    Future.microtask(() {
      if (ref.mounted) refresh();
    });
    return const InvoiceListState(loading: true);
  }

  /// Vuelve a la primera página.
  Future<void> refresh() async {
    state = state.copyWith(loading: true, clearFailure: true);
    try {
      final page = await ref
          .read(invoiceHistoryRepositoryProvider)
          .fetchPage(page: 1, perPage: perPage);
      if (!ref.mounted) return;
      state = InvoiceListState(
        facturas: page.facturas,
        total: page.total,
        page: 1,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, failure: error);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true, clearFailure: true);
    try {
      final next = state.page + 1;
      final page = await ref
          .read(invoiceHistoryRepositoryProvider)
          .fetchPage(page: next, perPage: perPage);
      if (!ref.mounted) return;
      final known = {for (final f in state.facturas) f.id};
      state = InvoiceListState(
        facturas: [
          ...state.facturas,
          for (final f in page.facturas)
            if (!known.contains(f.id)) f,
        ],
        // Si la página llega vacía no se piden más.
        total: page.facturas.isEmpty ? state.facturas.length : page.total,
        page: next,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(loadingMore: false, failure: error);
    }
  }

  /// Actualiza una factura de la lista tras verla en detalle.
  void replace(InvoiceRecord record) {
    if (!state.facturas.any((f) => f.id == record.id)) return;
    state = state.copyWith(
      facturas: [
        for (final f in state.facturas)
          if (f.id == record.id) record else f,
      ],
    );
  }
}

/// Detalle de una factura (HIS-002) con sus adjuntos (ADJ-001).
final invoiceDetailControllerProvider = AsyncNotifierProvider.autoDispose
    .family<InvoiceDetailController, InvoiceRecord, String>(
      InvoiceDetailController.new,
    );

class InvoiceDetailController extends AsyncNotifier<InvoiceRecord> {
  final String id;

  InvoiceDetailController(this.id);

  @override
  Future<InvoiceRecord> build() async {
    final record = await ref
        .read(invoiceHistoryRepositoryProvider)
        .fetchInvoice(id);
    ref.read(invoiceListControllerProvider.notifier).replace(record);
    return record;
  }

  Future<void> reload() async {
    state = const AsyncLoading<InvoiceRecord>();
    state = await AsyncValue.guard(build);
  }

  Future<void> addAttachment({
    required List<int> bytes,
    required String filename,
    required String categoria,
    String? descripcion,
  }) async {
    final attachment = await ref
        .read(invoiceHistoryRepositoryProvider)
        .uploadAttachment(
          id,
          bytes: bytes,
          filename: filename,
          categoria: categoria,
          descripcion: descripcion,
        );
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(adjuntos: [...current.adjuntos, attachment]),
    );
  }

  Future<void> removeAttachment(String attachmentId) async {
    await ref
        .read(invoiceHistoryRepositoryProvider)
        .deleteAttachment(id, attachmentId);
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        adjuntos: [
          for (final a in current.adjuntos)
            if (a.id != attachmentId) a,
        ],
      ),
    );
  }
}

/// Facturas con ubicación para el mapa (HIS-003): hasta 5 páginas de 100.
final invoiceMapProvider = FutureProvider.autoDispose<List<InvoiceRecord>>((
  ref,
) async {
  final repository = ref.read(invoiceHistoryRepositoryProvider);
  final result = <InvoiceRecord>[];
  for (var page = 1; page <= 5; page++) {
    final data = await repository.fetchPage(page: page, perPage: 100);
    result.addAll(data.facturas);
    if (data.facturas.isEmpty || result.length >= data.total) break;
  }
  return result.where((f) => f.hasLocation).toList();
});
