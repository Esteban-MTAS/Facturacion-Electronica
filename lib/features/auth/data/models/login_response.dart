import '../../domain/entities/auth_session.dart';
import 'user_model.dart';

class LoginResponse extends AuthSession {
  const LoginResponse({
    required super.token,
    required super.expira,
    required super.debeCambiarClave,
    required super.usuario,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      token: json['token'] as String,
      expira: DateTime.parse(json['expira'] as String),
      debeCambiarClave: json['debe_cambiar_clave'] as bool,
      usuario: UserModel.fromJson(json['usuario'] as Map<String, dynamic>),
    );
  }
}
