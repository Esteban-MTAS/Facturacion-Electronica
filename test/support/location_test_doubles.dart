// Dobles de prueba del módulo de ubicación (FAC-002).
//
// Ninguno usa el GPS: las coordenadas son ficticias y solo existen en las
// pruebas.

import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:geolocator/geolocator.dart';

import 'package:facturacion_electronica/features/location/application/location_providers.dart';
import 'package:facturacion_electronica/features/location/domain/entities/geo_location.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';
import 'package:facturacion_electronica/features/location/domain/services/location_service.dart';

final fakeReadingTime = DateTime(2026, 12, 7, 10, 30);

GeoLocation fakeGeoLocation({
  double latitud = 18.4861,
  double longitud = -69.9312,
  DateTime? obtenidaEn,
  bool aproximada = false,
}) {
  return GeoLocation(
    latitud: latitud,
    longitud: longitud,
    precisionMetros: 12.4,
    obtenidaEn: obtenidaEn ?? fakeReadingTime,
    aproximada: aproximada,
  );
}

/// [LocationService] en memoria.
class FakeLocationService implements LocationService {
  /// Resultados en orden; el último se repite.
  final List<Object> results;

  /// Si existe, cada lectura espera a que se complete.
  Completer<void>? gate;

  int calls = 0;
  int locationSettingsCalls = 0;
  int appSettingsCalls = 0;
  bool settingsOpen = true;

  FakeLocationService({List<Object>? results})
    : results = results ?? [fakeGeoLocation()];

  @override
  Future<GeoLocation> currentLocation() async {
    final result = results[calls < results.length ? calls : results.length - 1];
    calls++;

    if (gate != null) await gate!.future;

    if (result is LocationFailure) throw LocationException(result);
    if (result is GeoLocation) return result;
    throw result;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsCalls++;
    return settingsOpen;
  }

  @override
  Future<bool> openAppSettings() async {
    appSettingsCalls++;
    return settingsOpen;
  }
}

class LocationTestDoubles {
  final FakeLocationService service;
  DateTime now;

  LocationTestDoubles({List<Object>? results, DateTime? now})
    : service = FakeLocationService(results: results),
      now = now ?? fakeReadingTime;

  List<Override> get overrides => [
    locationServiceProvider.overrideWithValue(service),
    locationClockProvider.overrideWithValue(() => now),
  ];
}

Position fakePosition({
  double latitude = 18.4861,
  double longitude = -69.9312,
  double accuracy = 12.4,
  bool isMocked = false,
}) {
  return Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: fakeReadingTime,
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
    isMocked: isMocked,
  );
}

/// Plataforma de `geolocator` simulada para probar
/// `GeolocatorLocationService` sin dispositivo.
class FakeGeolocatorPlatform implements GeolocatorPlatform {
  bool serviceEnabled = true;
  LocationPermission permission = LocationPermission.whileInUse;

  /// Respuesta del diálogo de permiso.
  LocationPermission requestResult = LocationPermission.whileInUse;

  /// Posición devuelta o error lanzado por `getCurrentPosition`.
  Object position = fakePosition();

  LocationAccuracyStatus accuracyStatus = LocationAccuracyStatus.precise;

  int requestCalls = 0;
  int positionCalls = 0;
  LocationSettings? lastSettings;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    permission = requestResult;
    return requestResult;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    positionCalls++;
    lastSettings = locationSettings;
    final value = position;
    if (value is Position) return value;
    throw value;
  }

  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => accuracyStatus;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
