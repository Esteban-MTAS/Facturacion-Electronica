import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/geolocator_location_service.dart';
import '../domain/services/location_service.dart';

/// Ubicación real del dispositivo. Las pruebas lo sustituyen por un doble.
final locationServiceProvider = Provider<LocationService>((ref) {
  return GeolocatorLocationService();
});

/// Reloj usado para decidir si una lectura sigue vigente.
final locationClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});
