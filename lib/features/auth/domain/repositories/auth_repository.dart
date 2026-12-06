import '../entities/auth_session.dart';
import '../entities/auth_user.dart';

abstract interface class AuthRepository {
  Future<AuthUser> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
  });

  Future<AuthSession> login({required String correo, required String clave});
}
