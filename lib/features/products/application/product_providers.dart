import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';
import '../data/datasources/product_remote_data_source.dart';
import '../data/repositories/product_repository_impl.dart';
import '../domain/entities/product.dart';
import '../domain/repositories/product_repository.dart';

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepositoryImpl(
    ProductRemoteDataSource(ref.watch(apiClientProvider)),
  );
});

/// Lista de productos con búsqueda en el servidor (PRO-001).
final productsControllerProvider =
    AsyncNotifierProvider<ProductsController, List<Product>>(
      ProductsController.new,
    );

class ProductsController extends AsyncNotifier<List<Product>> {
  String _query = '';

  String get query => _query;

  @override
  Future<List<Product>> build() =>
      ref.read(productRepositoryProvider).fetchProducts(query: _query);

  Future<void> search(String text) async {
    _query = text.trim();
    await refresh();
  }

  /// Vuelve a cargar. Si falla y ya había datos, los conserva y relanza el
  /// error para que la pantalla lo avise.
  Future<void> refresh() async {
    final previous = state;
    if (!previous.hasValue) state = const AsyncLoading<List<Product>>();
    try {
      final list = await ref
          .read(productRepositoryProvider)
          .fetchProducts(query: _query);
      state = AsyncValue.data(list);
    } on ApiException catch (error, stack) {
      if (previous.hasValue) {
        state = AsyncValue.data(previous.requireValue);
        rethrow;
      }
      state = AsyncValue.error(error, stack);
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
  }

  Future<Product> create(ProductInput input) async {
    final created = await ref.read(productRepositoryProvider).create(input);
    final list = [
      ...(state.value ?? const <Product>[]),
      created,
    ]..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    state = AsyncValue.data(list);
    return created;
  }

  Future<Product> edit(String id, ProductInput input) async {
    final updated = await ref.read(productRepositoryProvider).update(id, input);
    state = AsyncValue.data([
      for (final p in state.value ?? const <Product>[])
        if (p.id == id) updated else p,
    ]);
    return updated;
  }

  Future<void> delete(String id) async {
    await ref.read(productRepositoryProvider).delete(id);
    state = AsyncValue.data([
      for (final p in state.value ?? const <Product>[])
        if (p.id != id) p,
    ]);
  }
}
