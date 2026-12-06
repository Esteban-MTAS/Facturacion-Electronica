class AuthUser {
  final String id;
  final String correo;
  final String nombre;
  final String apellido;
  final String matricula;
  final DateTime? creado;
  final DateTime? ultimoLogin;
  final String? fotoUrl;

  const AuthUser({
    required this.id,
    required this.correo,
    required this.nombre,
    required this.apellido,
    required this.matricula,
    this.creado,
    this.ultimoLogin,
    this.fotoUrl,
  });

  String get nombreCompleto => '$nombre $apellido'.trim();
}
