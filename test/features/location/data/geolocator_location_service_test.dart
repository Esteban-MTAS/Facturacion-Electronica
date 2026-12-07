import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:facturacion_electronica/features/location/data/geo_location_request.dart';
import 'package:facturacion_electronica/features/location/data/geolocator_location_service.dart';
import 'package:facturacion_electronica/features/location/domain/entities/geo_location.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';

import '../../../support/location_test_doubles.dart';

Matcher _fails(LocationFailure failure) => throwsA(
  isA<LocationException>().having((e) => e.failure, 'failure', failure),
);

void main() {
  late FakeGeolocatorPlatform platform;
  late GeolocatorLocationService service;

  setUp(() {
    platform = FakeGeolocatorPlatform();
    service = GeolocatorLocationService(platform: platform);
  });

  test(
    'con permiso devuelve una lectura nueva, precisa y con límite',
    () async {
      final location = await service.currentLocation();

      expect(location.latitud, 18.4861);
      expect(location.longitud, -69.9312);
      expect(location.precisionMetros, 12.4);
      expect(location.obtenidaEn, fakeReadingTime);
      expect(location.aproximada, isFalse);

      expect(platform.requestCalls, 0);
      expect(platform.lastSettings?.accuracy, LocationAccuracy.high);
      expect(
        platform.lastSettings?.timeLimit,
        GeolocatorLocationService.defaultTimeLimit,
      );
    },
  );

  test('GPS desactivado: no pide permiso ni posición', () async {
    platform.serviceEnabled = false;

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.serviceDisabled),
    );
    expect(platform.requestCalls, 0);
    expect(platform.positionCalls, 0);
  });

  test('sin permiso lo pide y continúa si se concede', () async {
    platform.permission = LocationPermission.denied;

    final location = await service.currentLocation();

    expect(platform.requestCalls, 1);
    expect(location.latitud, 18.4861);
  });

  test('permiso rechazado en el diálogo', () async {
    platform
      ..permission = LocationPermission.denied
      ..requestResult = LocationPermission.denied;

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.permissionDenied),
    );
    expect(platform.positionCalls, 0);
  });

  test('permiso bloqueado tras el diálogo', () async {
    platform
      ..permission = LocationPermission.denied
      ..requestResult = LocationPermission.deniedForever;

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.permissionDeniedForever),
    );
  });

  test('permiso bloqueado: no muestra el diálogo', () async {
    platform.permission = LocationPermission.deniedForever;

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.permissionDeniedForever),
    );
    expect(platform.requestCalls, 0);
  });

  test('tiempo agotado', () async {
    platform.position = TimeoutException('sin señal');

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.timeout),
    );
  });

  test('errores de la plataforma durante la lectura', () async {
    platform.position = const LocationServiceDisabledException();
    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.serviceDisabled),
    );

    platform.position = const PermissionDeniedException('denegado');
    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.permissionDenied),
    );

    platform.position = const PermissionRequestInProgressException('en curso');
    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.unavailable),
    );

    platform.position = PlatformException(code: 'ERROR');
    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.unavailable),
    );
  });

  test('rechaza una ubicación simulada', () async {
    platform.position = fakePosition(isMocked: true);

    await expectLater(
      service.currentLocation(),
      _fails(LocationFailure.mocked),
    );
  });

  test('rechaza coordenadas imposibles', () async {
    for (final (lat, lon) in [
      (0.0, 0.0),
      (91.0, 10.0),
      (10.0, -181.0),
      (double.nan, 10.0),
    ]) {
      platform.position = fakePosition(latitude: lat, longitude: lon);

      await expectLater(
        service.currentLocation(),
        _fails(LocationFailure.invalidCoordinates),
      );
    }
  });

  test('marca la ubicación aproximada (Android 12+)', () async {
    platform.accuracyStatus = LocationAccuracyStatus.reduced;

    final location = await service.currentLocation();

    expect(location.aproximada, isTrue);
  });

  test('campos para el cuerpo de POST /facturas', () {
    expect(fakeGeoLocation().toRequestFields(), {
      'latitud': 18.4861,
      'longitud': -69.9312,
    });
  });

  test('vigencia de una lectura', () {
    final location = fakeGeoLocation();
    const maxAge = Duration(minutes: 2);

    expect(location.isFresh(fakeReadingTime, maxAge), isTrue);
    expect(
      location.isFresh(fakeReadingTime.add(const Duration(minutes: 2)), maxAge),
      isTrue,
    );
    expect(
      location.isFresh(fakeReadingTime.add(const Duration(minutes: 3)), maxAge),
      isFalse,
    );
    expect(GeoLocation.isValidCoordinate(-90, 180), isTrue);
  });

  test('cada error tiene un mensaje y la acción de ajustes adecuada', () {
    for (final failure in LocationFailure.values) {
      expect(failure.message, isNotEmpty);
    }

    expect(
      LocationFailure.serviceDisabled.settingsTarget,
      LocationSettingsTarget.locationSettings,
    );
    expect(
      LocationFailure.permissionDeniedForever.settingsTarget,
      LocationSettingsTarget.appSettings,
    );
    expect(LocationFailure.permissionDenied.settingsTarget, isNull);
    expect(LocationFailure.timeout.settingsTarget, isNull);
  });
}
