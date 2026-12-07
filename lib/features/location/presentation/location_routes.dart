/// Rutas del módulo de ubicación (FAC-002). Son rutas protegidas:
/// `AuthRouteGuard` exige una sesión activa.
abstract final class LocationRoutes {
  /// Comprobación del permiso y del GPS antes de facturar.
  static const check = '/ubicacion';
}
