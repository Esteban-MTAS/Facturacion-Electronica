/// Motivos por los que no se pudo obtener la ubicación (FAC-002).
enum LocationFailure {
  /// La ubicación del dispositivo está desactivada.
  serviceDisabled,

  /// El usuario rechazó el permiso; se puede volver a pedir.
  permissionDenied,

  /// El permiso está bloqueado: solo se cambia desde los ajustes.
  permissionDeniedForever,

  /// El GPS no respondió dentro del tiempo límite.
  timeout,

  /// La lectura viene de una aplicación de ubicación simulada.
  mocked,

  /// El GPS devolvió coordenadas imposibles.
  invalidCoordinates,

  /// Cualquier otro error de la plataforma.
  unavailable;

  String get message => switch (this) {
    serviceDisabled =>
      'La ubicación del teléfono está desactivada. Actívala para emitir '
          'facturas.',
    permissionDenied =>
      'Se necesita el permiso de ubicación: cada factura lleva la ubicación '
          'real del teléfono.',
    permissionDeniedForever =>
      'El permiso de ubicación está bloqueado. Actívalo en los ajustes de '
          'la aplicación.',
    timeout =>
      'No se pudo obtener la ubicación a tiempo. Comprueba la señal del GPS '
          'e inténtalo de nuevo.',
    mocked =>
      'La ubicación proviene de una aplicación de ubicación simulada. '
          'Desactívala para emitir facturas.',
    invalidCoordinates =>
      'El GPS devolvió una ubicación no válida. Inténtalo de nuevo.',
    unavailable => 'No se pudo obtener la ubicación. Inténtalo de nuevo.',
  };

  /// Acción que la pantalla debe ofrecer además de «Reintentar».
  LocationSettingsTarget? get settingsTarget => switch (this) {
    serviceDisabled => LocationSettingsTarget.locationSettings,
    permissionDeniedForever => LocationSettingsTarget.appSettings,
    _ => null,
  };
}

/// Ajustes del sistema que resuelven un [LocationFailure].
enum LocationSettingsTarget { locationSettings, appSettings }

class LocationException implements Exception {
  final LocationFailure failure;

  const LocationException(this.failure);

  String get message => failure.message;

  @override
  String toString() => 'LocationException(${failure.name})';
}
