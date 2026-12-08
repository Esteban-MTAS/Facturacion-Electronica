/// Noticia de facturación electrónica (`GET /noticias`).
class NewsItem {
  final int id;
  final String titulo;
  final String descripcion;
  final String? imagen;
  final DateTime? fecha;
  final String? url;

  /// Solo en el detalle (`GET /noticias/{id}`).
  final String? contenido;

  const NewsItem({
    required this.id,
    required this.titulo,
    this.descripcion = '',
    this.imagen,
    this.fecha,
    this.url,
    this.contenido,
  });
}

class NewsPage {
  final List<NewsItem> noticias;
  final int total;

  const NewsPage({required this.noticias, required this.total});
}

/// Auth: matrícula. Lanza `ApiException`.
abstract interface class NewsRepository {
  Future<NewsPage> fetchPage({int page = 1, int perPage = 10});

  Future<NewsItem> fetchDetail(int id);
}
