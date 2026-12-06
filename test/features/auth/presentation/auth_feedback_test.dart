import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/features/auth/application/auth_state.dart';
import 'package:facturacion_electronica/features/auth/presentation/auth_feedback.dart';

import '../../../support/auth_test_doubles.dart';

void main() {
  group('Mensajes de sesión', () {
    const loading = AuthState(status: AuthStatus.loading);

    test('Muestra los errores una sola vez', () {
      const failure = AuthState(
        status: AuthStatus.failure,
        message: 'Correo o contraseña incorrectos.',
      );

      expect(
        authFeedbackMessage(loading, failure),
        'Correo o contraseña incorrectos.',
      );
      expect(authFeedbackMessage(failure, failure), isNull);
    });

    test('Añade la espera de HTTP 429', () {
      const limited = AuthState(
        status: AuthStatus.failure,
        message: 'Demasiadas solicitudes.',
        retryAfter: 90,
      );

      expect(
        authFeedbackMessage(loading, limited),
        'Demasiadas solicitudes. Podrás reintentar en 2 minutos.',
      );
    });

    test('Omite los errores que muestra la pantalla de carga', () {
      const retry = AuthState(
        status: AuthStatus.failure,
        message: 'No se pudo establecer conexión.',
        canRetryRestore: true,
      );

      expect(authFeedbackMessage(loading, retry), isNull);
    });

    test('Muestra registro, logout y cierres pendientes', () {
      expect(
        authFeedbackMessage(
          loading,
          const AuthState(
            status: AuthStatus.registered,
            message: 'Usuario registrado correctamente.',
          ),
        ),
        'Usuario registrado correctamente.',
      );
      expect(
        authFeedbackMessage(
          loading,
          const AuthState(message: 'Sesión cerrada correctamente.'),
        ),
        'Sesión cerrada correctamente.',
      );
    });

    test('No muestra mensajes de éxito del login ni estados vacíos', () {
      expect(
        authFeedbackMessage(
          loading,
          AuthState(
            status: AuthStatus.authenticated,
            session: fakeSession(),
            message: 'Sesión iniciada correctamente.',
          ),
        ),
        isNull,
      );
      expect(
        authFeedbackMessage(
          loading,
          AuthState(
            status: AuthStatus.passwordChangeRequired,
            session: fakeSession(debeCambiarClave: true),
            message: 'Debes cambiar tu contraseña.',
          ),
        ),
        isNull,
      );
      expect(authFeedbackMessage(loading, const AuthState()), isNull);
    });

    test('Formatea el tiempo de espera', () {
      expect(retryAfterText(45), '45 s');
      expect(retryAfterText(60), '1 minuto');
      expect(retryAfterText(61), '2 minutos');
    });
  });
}
