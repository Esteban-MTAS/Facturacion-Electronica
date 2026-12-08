import '../../../../core/network/api_response.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/product_repository.dart';
import '../datasources/product_remote_data_source.dart';

class ProductRepositoryImpl implements ProductRepository {
  final ProductRemoteDataSource _remote;

  ProductRepositoryImpl(this._remote);

  @override
  Future<List<Product>> fetchProducts({String? query}) =>
      guardApi(() => _remote.fetchProducts(query: query));

  @override
  Future<Product> create(ProductInput input) =>
      guardApi(() => _remote.create(input));

  @override
  Future<Product> update(String id, ProductInput input) =>
      guardApi(() => _remote.update(id, input));

  @override
  Future<void> delete(String id) => guardApi(() => _remote.delete(id));
}
