import '../../domain/entities/password_reset.dart';

/// Respuesta 200 de `POST /auth/reset`: `{ ok, mensaje, clave_temporal }`.
class PasswordResetResponse extends PasswordReset {
  const PasswordResetResponse({
    required super.mensaje,
    required super.claveTemporal,
  });

  /// Lanza [FormatException] si falta `clave_temporal`: sin ella la respuesta
  /// no sirve al usuario.
  factory PasswordResetResponse.fromJson(Map<String, dynamic> json) {
    final clave = json['clave_temporal'];

    if (clave is! String || clave.trim().isEmpty) {
      throw const FormatException('Falta la clave temporal.');
    }

    final mensaje = json['mensaje'];

    return PasswordResetResponse(
      mensaje: mensaje is String && mensaje.trim().isNotEmpty
          ? mensaje.trim()
          : 'Clave temporal generada.',
      claveTemporal: clave,
    );
  }
}
