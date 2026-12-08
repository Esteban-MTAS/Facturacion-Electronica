import '../entities/product.dart';

/// Catálogo de productos (`/productos`, auth: token de sesión).
///
/// Todos los métodos lanzan `ApiException` ante errores de red, HTTP o
/// respuestas inválidas.
abstract interface class ProductRepository {
  /// `GET /productos` con búsqueda en nombre, código o descripción.
  Future<List<Product>> fetchProducts({String? query});

  Future<Product> create(ProductInput input);

  /// `PUT /productos/{id}`.
  Future<Product> update(String id, ProductInput input);

  Future<void> delete(String id);
}
