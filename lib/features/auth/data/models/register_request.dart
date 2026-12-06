class RegisterRequest {
  final String correo;
  final String nombre;
  final String apellido;
  final String clave;

  const RegisterRequest({
    required this.correo,
    required this.nombre,
    required this.apellido,
    required this.clave,
  });

  Map<String, dynamic> toJson() {
    return {
      'correo': correo.trim(),
      'nombre': nombre.trim(),
      'apellido': apellido.trim(),
      'clave': clave,
    };
  }
}
