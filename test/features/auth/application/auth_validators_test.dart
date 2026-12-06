import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/auth/application/auth_validators.dart';

void main() {
  group('Validadores de autenticación', () {
    test('Valida correctamente el correo electrónico', () {
      expect(AuthValidators.correo('usuario@example.com'), isNull);

      expect(AuthValidators.correo(' usuario@example.com '), isNull);

      expect(AuthValidators.correo('correo-invalido'), isNotNull);
      expect(AuthValidators.correo(''), isNotNull);
      expect(AuthValidators.correo(null), isNotNull);
    });

    test('Valida el nombre del usuario', () {
      expect(AuthValidators.nombre('Esteban'), isNull);
      expect(AuthValidators.nombre(''), isNotNull);
      expect(AuthValidators.nombre('   '), isNotNull);
      expect(AuthValidators.nombre(null), isNotNull);
    });

    test('Valida el apellido del usuario', () {
      expect(AuthValidators.apellido('Mata'), isNull);
      expect(AuthValidators.apellido(''), isNotNull);
      expect(AuthValidators.apellido('   '), isNotNull);
    });

    test('Valida la contraseña de registro', () {
      expect(AuthValidators.claveRegistro('abc123'), isNull);
      expect(AuthValidators.claveRegistro('12345'), isNotNull);
      expect(AuthValidators.claveRegistro(''), isNotNull);
      expect(AuthValidators.claveRegistro('      '), isNotNull);
    });

    test('Valida la contraseña de inicio de sesión', () {
      expect(AuthValidators.claveLogin('abc123'), isNull);
      expect(AuthValidators.claveLogin(''), isNotNull);
      expect(AuthValidators.claveLogin(null), isNotNull);
    });

    test('Comprueba que las contraseñas coincidan', () {
      expect(AuthValidators.confirmarClave('abc123', 'abc123'), isNull);

      expect(AuthValidators.confirmarClave('abc124', 'abc123'), isNotNull);

      expect(AuthValidators.confirmarClave('', 'abc123'), isNotNull);
    });
  });
}
