import '../domain/entities/geo_location.dart';

/// Campos de ubicación para el cuerpo de `POST /facturas`, de las notas de
/// crédito y débito y de `POST /borradores/{id}/emitir` (OpenAPI 1.5.0).
extension GeoLocationRequest on GeoLocation {
  Map<String, double> toRequestFields() => {
    'latitud': latitud,
    'longitud': longitud,
  };
}
