/// Resultado de `POST /auth/reset`.
///
/// Según el contrato, la clave temporal dura 1 hora y es de un solo uso. Solo
/// se conserva en memoria mientras el usuario la necesita: nunca se guarda en
/// almacenamiento persistente ni se registra en logs.
class PasswordReset {
  final String mensaje;
  final String claveTemporal;

  const PasswordReset({required this.mensaje, required this.claveTemporal});

  @override
  String toString() => 'PasswordReset(mensaje: $mensaje)';
}
