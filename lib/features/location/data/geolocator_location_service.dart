import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../domain/entities/geo_location.dart';
import '../domain/location_failure.dart';
import '../domain/services/location_service.dart';

/// [LocationService] sobre `geolocator` (FusedLocationProvider en Android).
///
/// - Siempre pide una lectura nueva: no usa la última posición conocida,
///   que puede ser antigua o de otro lugar.
/// - Rechaza las ubicaciones simuladas y las coordenadas imposibles.
/// - No registra coordenadas en los logs.
class GeolocatorLocationService implements LocationService {
  /// Tiempo máximo para obtener una lectura.
  static const defaultTimeLimit = Duration(seconds: 30);

  final GeolocatorPlatform _platform;
  final Duration timeLimit;

  GeolocatorLocationService({
    GeolocatorPlatform? platform,
    this.timeLimit = defaultTimeLimit,
  }) : _platform = platform ?? GeolocatorPlatform.instance;

  @override
  Future<GeoLocation> currentLocation() async {
    try {
      if (!await _platform.isLocationServiceEnabled()) {
        throw const LocationException(LocationFailure.serviceDisabled);
      }

      await _ensurePermission();

      final position = _validated(
        await _platform.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: timeLimit,
          ),
        ),
      );

      return GeoLocation(
        latitud: position.latitude,
        longitud: position.longitude,
        precisionMetros: position.accuracy,
        obtenidaEn: position.timestamp,
        aproximada: await _isApproximate(),
      );
    } on LocationException {
      rethrow;
    } on TimeoutException {
      throw const LocationException(LocationFailure.timeout);
    } on LocationServiceDisabledException {
      throw const LocationException(LocationFailure.serviceDisabled);
    } on PermissionDeniedException {
      throw const LocationException(LocationFailure.permissionDenied);
    } catch (_) {
      // Incluye PermissionRequestInProgressException,
      // PermissionDefinitionsNotFoundException y PlatformException.
      throw const LocationException(LocationFailure.unavailable);
    }
  }

  Future<void> _ensurePermission() async {
    var permission = await _platform.checkPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await _platform.requestPermission();
    }

    switch (permission) {
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        return;
      case LocationPermission.deniedForever:
        throw const LocationException(LocationFailure.permissionDeniedForever);
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        throw const LocationException(LocationFailure.permissionDenied);
    }
  }

  Position _validated(Position position) {
    if (position.isMocked) {
      throw const LocationException(LocationFailure.mocked);
    }
    if (!GeoLocation.isValidCoordinate(position.latitude, position.longitude)) {
      throw const LocationException(LocationFailure.invalidCoordinates);
    }
    return position;
  }

  /// Android 12+ permite conceder solo la ubicación aproximada.
  Future<bool> _isApproximate() async {
    try {
      return await _platform.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openLocationSettings() => _platform.openLocationSettings();

  @override
  Future<bool> openAppSettings() => _platform.openAppSettings();
}
