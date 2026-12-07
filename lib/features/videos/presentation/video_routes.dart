/// Rutas del módulo de videos (COM-002). Son rutas protegidas:
/// `AuthRouteGuard` exige una sesión activa.
abstract final class VideoRoutes {
  static const catalog = '/videos';

  /// Nombre del parámetro de ruta con el `id` del video.
  static const videoIdParam = 'videoId';

  static String player(String videoId) =>
      '$catalog/${Uri.encodeComponent(videoId)}';
}
