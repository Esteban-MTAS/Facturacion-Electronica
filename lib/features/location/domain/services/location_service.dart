import '../entities/geo_location.dart';

/// Acceso a la ubicación real del dispositivo (FAC-002).
abstract interface class LocationService {
  /// Pide el permiso si hace falta y devuelve una lectura nueva del GPS.
  ///
  /// Lanza `LocationException` si no hay una ubicación real disponible.
  Future<GeoLocation> currentLocation();

  /// Abre los ajustes de ubicación del sistema.
  Future<bool> openLocationSettings();

  /// Abre los ajustes de la aplicación (permisos).
  Future<bool> openAppSettings();
}
