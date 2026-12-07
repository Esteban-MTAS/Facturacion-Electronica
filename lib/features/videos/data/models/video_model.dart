import '../../domain/entities/video.dart';

/// Conversión de la respuesta de `GET /videos` (OpenAPI 1.5.0).
///
/// ```json
/// {"ok": true, "videos": [{"id": "…", "nombre": "…",
///   "codigo_youtube": "oPc71x6FSCE", "url": "…", "embed": "…",
///   "miniatura": "https://img.youtube.com/vi/oPc71x6FSCE/hqdefault.jpg"}]}
/// ```
///
/// El contrato no marca campos obligatorios. Un video sin un
/// `codigo_youtube` válido no se puede reproducir y se descarta; si la lista
/// trae elementos y ninguno es válido, la respuesta se considera inválida.
abstract final class VideoModel {
  static const untitled = 'Video sin título';

  /// Identificador de YouTube: 11 caracteres `[A-Za-z0-9_-]`.
  static final _youtubeId = RegExp(r'^[A-Za-z0-9_-]{11}$');

  /// Devuelve los videos válidos o lanza [FormatException] si la estructura
  /// no coincide con el contrato.
  static List<Video> listFromResponse(Object? data) {
    if (data is! Map || data['ok'] != true) {
      throw const FormatException('Respuesta sin ok: true.');
    }

    final rawVideos = data['videos'];

    if (rawVideos is! List) {
      throw const FormatException('La respuesta no contiene la lista videos.');
    }

    final videos = <Video>[];
    final ids = <String>{};

    for (final raw in rawVideos) {
      final video = tryParse(raw);

      // Un `id` repetido rompería las claves de la lista: se conserva el
      // primero.
      if (video != null && ids.add(video.id)) {
        videos.add(video);
      }
    }

    if (rawVideos.isNotEmpty && videos.isEmpty) {
      throw const FormatException('Ningún video del catálogo es válido.');
    }

    return List.unmodifiable(videos);
  }

  /// Convierte un elemento de `videos`, o devuelve `null` si no es
  /// reproducible.
  static Video? tryParse(Object? raw) {
    if (raw is! Map) return null;

    final codigo = _string(raw['codigo_youtube']);

    if (codigo == null || !_youtubeId.hasMatch(codigo)) return null;

    final nombre = _string(raw['nombre']);

    return Video(
      id: _string(raw['id']) ?? codigo,
      nombre: nombre == null || nombre.isEmpty ? untitled : nombre,
      codigoYoutube: codigo,
      url: _httpsUri(raw['url']),
      miniatura: _httpsUri(raw['miniatura']),
    );
  }

  static String? _string(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    if (value is num) return value.toString();

    return null;
  }

  /// Solo se aceptan URL `https` absolutas: la aplicación no permite tráfico
  /// sin cifrar (`usesCleartextTraffic="false"`).
  static Uri? _httpsUri(Object? value) {
    final text = _string(value);

    if (text == null) return null;

    final uri = Uri.tryParse(text);

    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return null;
    }

    return uri;
  }
}
