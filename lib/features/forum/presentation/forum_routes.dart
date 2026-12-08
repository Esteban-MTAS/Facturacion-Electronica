/// Rutas del foro (COM-003). Protegidas por `AuthRouteGuard`.
abstract final class ForumRoutes {
  static const list = '/foro';

  static const ask = '/foro/preguntar';

  static const idParam = 'preguntaId';

  static const detailPattern = '/foro/pregunta/:$idParam';

  static String detail(String id) =>
      '/foro/pregunta/${Uri.encodeComponent(id)}';
}
