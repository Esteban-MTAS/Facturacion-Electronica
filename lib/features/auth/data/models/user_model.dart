import '../../domain/entities/auth_user.dart';

class UserModel extends AuthUser {
  const UserModel({
    required super.id,
    required super.correo,
    required super.nombre,
    required super.apellido,
    required super.matricula,
    super.creado,
    super.ultimoLogin,
    super.fotoUrl,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      correo: json['correo'] as String,
      nombre: json['nombre'] as String,
      apellido: json['apellido'] as String,
      matricula: json['matricula'] as String,
      creado: _parseDate(json['creado']),
      ultimoLogin: _parseDate(json['ultimo_login']),
      fotoUrl: json['foto_url'] as String?,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is! String) return null;

    return DateTime.tryParse(value);
  }
}
