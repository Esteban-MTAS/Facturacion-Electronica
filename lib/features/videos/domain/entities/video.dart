/// Video del catálogo de `GET /videos`.
///
/// Contrato (OpenAPI 1.5.0): `id`, `nombre`, `codigo_youtube`, `url`, `embed`
/// y `miniatura`. Los videos son de YouTube: se reproducen por
/// [codigoYoutube] y la miniatura es una URL pública de `img.youtube.com`.
class Video {
  final String id;
  final String nombre;

  /// Identificador de YouTube (11 caracteres), ya validado.
  final String codigoYoutube;

  /// Página del video en YouTube (`https`), o `null` si no es válida.
  final Uri? url;

  /// Miniatura (`https`), o `null` si falta o no es válida.
  final Uri? miniatura;

  const Video({
    required this.id,
    required this.nombre,
    required this.codigoYoutube,
    this.url,
    this.miniatura,
  });

  @override
  bool operator ==(Object other) =>
      other is Video &&
      other.id == id &&
      other.nombre == nombre &&
      other.codigoYoutube == codigoYoutube &&
      other.url == url &&
      other.miniatura == miniatura;

  @override
  int get hashCode => Object.hash(id, nombre, codigoYoutube, url, miniatura);
}
