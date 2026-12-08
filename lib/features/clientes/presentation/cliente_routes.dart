/// Rutas del módulo de clientes (CLI-001). Son rutas protegidas:
/// `AuthRouteGuard` exige una sesión activa.
abstract final class ClienteRoutes {
  static const nuevo = '/clientes/nuevo';

  /// Nombre del parámetro de ruta con el `id` del cliente.
  static const idParam = 'clienteId';

  static const editarPattern = '/clientes/:$idParam/editar';

  static String editar(String id) =>
      '/clientes/${Uri.encodeComponent(id)}/editar';
}
