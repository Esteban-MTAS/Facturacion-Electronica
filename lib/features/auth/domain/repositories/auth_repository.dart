import '../entities/auth_session.dart';
import '../entities/auth_user.dart';
import '../entities/password_reset.dart';

abstract interface class AuthRepository {
  Future<AuthUser> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
  });

  Future<AuthSession> login({required String correo, required String clave});

  /// Genera una clave temporal para [correo] (`POST /auth/reset`).
  Future<PasswordReset> resetPassword({required String correo});

  /// Cambia la contraseña de la sesión [token] (`POST /auth/cambiar-clave`).
  ///
  /// [actual] solo se envía si se proporciona; el contrato no la exige cuando
  /// la sesión se abrió con una clave temporal.
  Future<void> changePassword({
    required String token,
    required String nueva,
    String? actual,
  });
}
