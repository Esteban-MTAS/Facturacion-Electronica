/// Rutas del catálogo de productos (PRO-001). Protegidas por
/// `AuthRouteGuard`; la lista vive en la pestaña Productos de `MainShell`.
abstract final class ProductRoutes {
  static const create = '/productos/nuevo';

  static const idParam = 'productoId';

  static const editPattern = '/productos/:$idParam/editar';

  static String edit(String id) =>
      '/productos/${Uri.encodeComponent(id)}/editar';
}
