/// Rutas de noticias (COM-001). Protegidas por `AuthRouteGuard`.
abstract final class NewsRoutes {
  static const list = '/noticias';

  static const idParam = 'noticiaId';

  static String detail(int id) => '$list/$id';
}
