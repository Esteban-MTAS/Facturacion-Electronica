/// Cuerpo de `POST /auth/reset`: `{ correo }` (obligatorio).
class PasswordResetRequest {
  final String correo;

  const PasswordResetRequest({required this.correo});

  Map<String, dynamic> toJson() {
    return {'correo': correo.trim()};
  }
}
