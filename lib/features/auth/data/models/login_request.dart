class LoginRequest {
  final String correo;
  final String clave;

  const LoginRequest({required this.correo, required this.clave});

  Map<String, dynamic> toJson() {
    return {'correo': correo.trim(), 'clave': clave};
  }
}
