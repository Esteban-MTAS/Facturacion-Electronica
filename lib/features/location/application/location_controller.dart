import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/geo_location.dart';
import '../domain/location_failure.dart';
import 'location_providers.dart';

enum LocationStatus { idle, loading, ready, failure }

class LocationState {
  final LocationStatus status;
  final GeoLocation? location;
  final LocationFailure? failure;

  const LocationState({
    this.status = LocationStatus.idle,
    this.location,
    this.failure,
  });

  bool get isLoading => status == LocationStatus.loading;
}

/// Ubicación para emitir facturas (FAC-002).
///
/// La emisión (FAC-003) debe llamar a [obtain] justo antes de enviar la
/// factura y no enviarla si devuelve `null`: así nunca sale una factura sin
/// la ubicación real del momento.
final locationControllerProvider =
    NotifierProvider.autoDispose<LocationController, LocationState>(
      LocationController.new,
    );

class LocationController extends Notifier<LocationState> {
  /// Antigüedad máxima de una lectura para usarla en una factura.
  static const maxAge = Duration(minutes: 2);

  Future<GeoLocation?>? _inFlight;
  bool _awaitingSettings = false;

  @override
  LocationState build() => const LocationState();

  /// Devuelve la lectura actual si sigue vigente; si no, obtiene una nueva.
  Future<GeoLocation?> obtain() {
    final current = state.location;
    final now = ref.read(locationClockProvider)();

    if (state.status == LocationStatus.ready &&
        current != null &&
        current.isFresh(now, maxAge)) {
      return Future.value(current);
    }

    return refresh();
  }

  /// Pide una lectura nueva del GPS. Las llamadas simultáneas comparten la
  /// misma solicitud (Android no admite dos peticiones de permiso a la vez).
  Future<GeoLocation?> refresh() {
    return _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  }

  Future<GeoLocation?> _fetch() async {
    _awaitingSettings = false;
    state = LocationState(status: LocationStatus.loading);

    try {
      final location = await ref
          .read(locationServiceProvider)
          .currentLocation();
      if (!ref.mounted) return location;

      state = LocationState(status: LocationStatus.ready, location: location);
      return location;
    } on LocationException catch (error) {
      if (ref.mounted) {
        state = LocationState(
          status: LocationStatus.failure,
          failure: error.failure,
        );
      }
      return null;
    } catch (_) {
      if (ref.mounted) {
        state = const LocationState(
          status: LocationStatus.failure,
          failure: LocationFailure.unavailable,
        );
      }
      return null;
    }
  }

  /// Abre los ajustes que resuelven el error actual. Al volver a la app,
  /// [onAppResumed] repite la lectura.
  Future<void> openSettings() async {
    final target = state.failure?.settingsTarget;
    if (target == null) return;

    final service = ref.read(locationServiceProvider);
    final opened = switch (target) {
      LocationSettingsTarget.locationSettings =>
        await service.openLocationSettings(),
      LocationSettingsTarget.appSettings => await service.openAppSettings(),
    };

    if (ref.mounted) _awaitingSettings = opened;
  }

  /// Se llama cuando la app vuelve al primer plano.
  void onAppResumed() {
    if (_awaitingSettings) refresh();
  }
}
