import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/auth/data/models/user_model.dart';
import 'package:facturacion_electronica/features/auth/data/models/login_request.dart';
import 'package:facturacion_electronica/features/auth/data/models/register_request.dart';
import 'package:facturacion_electronica/features/auth/data/models/login_response.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';

void main() {
  final userJson = <String, dynamic>{
    'id': 'usuario-001',
    'correo': 'prueba@example.com',
    'nombre': 'Usuario',
    'apellido': 'Prueba',
    'matricula': '20240000',
    'creado': '2026-12-05T10:00:00Z',
    'ultimo_login': null,
    'foto_url': null,
  };

  group('Modelos de autenticación', () {
    test('Convierte correctamente el JSON del usuario', () {
      final user = UserModel.fromJson(userJson);

      expect(user.id, 'usuario-001');
      expect(user.correo, 'prueba@example.com');
      expect(user.nombreCompleto, 'Usuario Prueba');
      expect(user.matricula, '20240000');
      expect(user.creado, isNotNull);
    });

    test('Procesa correctamente los campos opcionales', () {
      final user = UserModel.fromJson(userJson);

      expect(user.ultimoLogin, isNull);
      expect(user.fotoUrl, isNull);
    });

    test('Genera correctamente el JSON de registro', () {
      const request = RegisterRequest(
        correo: ' prueba@example.com ',
        nombre: ' Usuario ',
        apellido: ' Prueba ',
        clave: 'clave_simulada',
      );

      expect(request.toJson(), {
        'correo': 'prueba@example.com',
        'nombre': 'Usuario',
        'apellido': 'Prueba',
        'clave': 'clave_simulada',
      });
    });

    test('Genera correctamente el JSON de login', () {
      const request = LoginRequest(
        correo: ' prueba@example.com ',
        clave: ' clave_simulada ',
      );

      expect(request.toJson(), {
        'correo': 'prueba@example.com',
        'clave': ' clave_simulada ',
      });
    });

    test('Procesa correctamente una respuesta de login', () {
      final expiration = DateTime.now().add(const Duration(hours: 1));

      final response = LoginResponse.fromJson({
        'ok': true,
        'token': '20240000.token_simulado',
        'expira': expiration.toIso8601String(),
        'debe_cambiar_clave': true,
        'usuario': userJson,
      });

      expect(response.token, '20240000.token_simulado');
      expect(response.usuario.id, 'usuario-001');
      expect(response.debeCambiarClave, isTrue);
      expect(response.isValid, isTrue);
    });
  });

  group('Validación de sesiones', () {
    test('Identifica una sesión expirada', () {
      final session = AuthSession(
        token: 'token_simulado',
        expira: DateTime.now().subtract(const Duration(hours: 1)),
        debeCambiarClave: false,
        usuario: UserModel.fromJson(userJson),
      );

      expect(session.isExpired, isTrue);
      expect(session.isValid, isFalse);
    });

    test('Rechaza una sesión sin token', () {
      final session = AuthSession(
        token: '',
        expira: DateTime.now().add(const Duration(hours: 1)),
        debeCambiarClave: false,
        usuario: UserModel.fromJson(userJson),
      );

      expect(session.isValid, isFalse);
    });
  });
}
