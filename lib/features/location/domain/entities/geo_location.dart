/// Ubicación real del dispositivo en el momento de obtenerla (FAC-002).
///
/// Solo se crea a partir de una lectura del GPS: la aplicación nunca
/// inventa ni fija coordenadas. `POST /facturas` exige `latitud` y
/// `longitud`.
class GeoLocation {
  final double latitud;
  final double longitud;

  /// Radio de error estimado, en metros.
  final double precisionMetros;

  /// Momento de la lectura según el dispositivo.
  final DateTime obtenidaEn;

  /// `true` si el usuario solo concedió la ubicación aproximada.
  final bool aproximada;

  const GeoLocation({
    required this.latitud,
    required this.longitud,
    required this.precisionMetros,
    required this.obtenidaEn,
    this.aproximada = false,
  });

  /// Coordenadas dentro de los rangos geográficos y distintas de (0, 0),
  /// valor que en la práctica solo aparece en lecturas sin señal.
  static bool isValidCoordinate(double latitud, double longitud) {
    if (!latitud.isFinite || !longitud.isFinite) return false;
    if (latitud < -90 || latitud > 90) return false;
    if (longitud < -180 || longitud > 180) return false;
    return !(latitud == 0 && longitud == 0);
  }

  /// La lectura sigue vigente si no tiene más de [maxAge].
  bool isFresh(DateTime now, Duration maxAge) {
    return now.difference(obtenidaEn) <= maxAge;
  }

  @override
  bool operator ==(Object other) =>
      other is GeoLocation &&
      other.latitud == latitud &&
      other.longitud == longitud &&
      other.precisionMetros == precisionMetros &&
      other.obtenidaEn == obtenidaEn &&
      other.aproximada == aproximada;

  @override
  int get hashCode =>
      Object.hash(latitud, longitud, precisionMetros, obtenidaEn, aproximada);
}
