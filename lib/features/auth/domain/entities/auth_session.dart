import 'auth_user.dart';

class AuthSession {
  final String token;
  final DateTime expira;
  final bool debeCambiarClave;
  final AuthUser usuario;

  const AuthSession({
    required this.token,
    required this.expira,
    required this.debeCambiarClave,
    required this.usuario,
  });

  bool get isExpired => !DateTime.now().isBefore(expira);

  bool get isValid => token.isNotEmpty && !isExpired;

  /// Misma sesión, sin la obligación de cambiar la contraseña.
  AuthSession withoutPasswordChange() {
    return AuthSession(
      token: token,
      expira: expira,
      debeCambiarClave: false,
      usuario: usuario,
    );
  }
}
