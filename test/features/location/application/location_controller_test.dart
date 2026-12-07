import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/location/application/location_controller.dart';
import 'package:facturacion_electronica/features/location/domain/location_failure.dart';

import '../../../support/location_test_doubles.dart';

void main() {
  late LocationTestDoubles doubles;
  late ProviderContainer container;
  late ProviderSubscription<LocationState> subscription;

  LocationController controller() =>
      container.read(locationControllerProvider.notifier);

  LocationState state() => subscription.read();

  void create({List<Object>? results}) {
    doubles = LocationTestDoubles(results: results);
    container = ProviderContainer(overrides: doubles.overrides);
    // El proveedor es autoDispose: se mantiene escuchándolo.
    subscription = container.listen(locationControllerProvider, (_, _) {});
  }

  tearDown(() => container.dispose());

  test('empieza sin lectura y sin pedir el GPS', () {
    create();

    expect(state().status, LocationStatus.idle);
    expect(doubles.service.calls, 0);
  });

  test('obtain obtiene la ubicación', () async {
    create();

    final location = await controller().obtain();

    expect(location, fakeGeoLocation());
    expect(state().status, LocationStatus.ready);
    expect(state().location, fakeGeoLocation());
  });

  test('obtain reutiliza una lectura vigente y renueva una antigua', () async {
    create();

    await controller().obtain();
    doubles.now = fakeReadingTime.add(const Duration(minutes: 1));
    await controller().obtain();
    expect(doubles.service.calls, 1);

    doubles.now = fakeReadingTime.add(const Duration(minutes: 3));
    await controller().obtain();
    expect(doubles.service.calls, 2);
  });

  test('error: devuelve null y lo expone para la pantalla', () async {
    create(results: [LocationFailure.permissionDenied]);

    final location = await controller().obtain();

    expect(location, isNull);
    expect(state().status, LocationStatus.failure);
    expect(state().failure, LocationFailure.permissionDenied);
    expect(state().location, isNull);
  });

  test('un error inesperado se trata como ubicación no disponible', () async {
    create(results: [StateError('inesperado')]);

    expect(await controller().refresh(), isNull);
    expect(state().failure, LocationFailure.unavailable);
  });

  test('reintento tras un error', () async {
    create(results: [LocationFailure.timeout, fakeGeoLocation()]);

    await controller().refresh();
    expect(state().failure, LocationFailure.timeout);

    final location = await controller().refresh();
    expect(location, fakeGeoLocation());
    expect(state().status, LocationStatus.ready);
  });

  test('las solicitudes simultáneas comparten una sola lectura', () async {
    create();
    doubles.service.gate = Completer<void>();

    final first = controller().refresh();
    final second = controller().obtain();
    expect(state().status, LocationStatus.loading);

    doubles.service.gate!.complete();
    expect(await first, fakeGeoLocation());
    expect(await second, fakeGeoLocation());
    expect(doubles.service.calls, 1);
  });

  test('ajustes: abre el destino correcto y repite al volver', () async {
    create(
      results: [
        LocationFailure.serviceDisabled,
        LocationFailure.permissionDeniedForever,
        fakeGeoLocation(),
      ],
    );

    await controller().refresh();
    await controller().openSettings();
    expect(doubles.service.locationSettingsCalls, 1);

    controller().onAppResumed();
    await Future<void>.delayed(Duration.zero);
    expect(state().failure, LocationFailure.permissionDeniedForever);

    await controller().openSettings();
    expect(doubles.service.appSettingsCalls, 1);

    controller().onAppResumed();
    await Future<void>.delayed(Duration.zero);
    expect(state().status, LocationStatus.ready);
    expect(doubles.service.calls, 3);
  });

  test(
    'sin pasar por los ajustes, volver a la app no repite la lectura',
    () async {
      create(results: [LocationFailure.permissionDenied]);

      await controller().refresh();
      await controller().openSettings(); // Sin destino: no hace nada.
      controller().onAppResumed();
      await Future<void>.delayed(Duration.zero);

      expect(doubles.service.calls, 1);
      expect(doubles.service.appSettingsCalls, 0);
      expect(doubles.service.locationSettingsCalls, 0);
    },
  );
}
