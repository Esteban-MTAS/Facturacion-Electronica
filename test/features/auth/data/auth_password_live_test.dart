// AUTH-003: prueba REAL contra la API (recuperación y cambio de contraseña).
//
// MODIFICA LA CONTRASEÑA DE LA CUENTA DE PRUEBAS. Está omitida por defecto y
// solo se ejecuta con autorización expresa de Esteban, con estas variables de
// entorno (nunca escritas en el código):
//
//   AUTH_TEST_ENABLED=1
//   AUTH003_LIVE_ENABLED=1          autorización específica de AUTH-003
//   AUTH_TEST_MATRICULA, AUTH_TEST_EMAIL, AUTH_TEST_PASSWORD
//   AUTH_TEST_NEW_PASSWORD          contraseña intermedia (mín. 6, distinta)
//
// Flujo (unas 9 llamadas, una sola ejecución, sin bucles):
//   1. POST /auth/reset                      → clave temporal (solo en memoria)
//   2. POST /auth/login con la clave temporal → debe_cambiar_clave = true
//   3. POST /auth/cambiar-clave (obligatorio) → AUTH_TEST_NEW_PASSWORD
//      + GET /auth/me: registra si la API conserva o cierra la sesión
//   4. POST /auth/cambiar-clave (voluntario)  → vuelve a AUTH_TEST_PASSWORD
//   5. POST /auth/logout y login con AUTH_TEST_PASSWORD para confirmar
//
// Al terminar, la cuenta conserva su contraseña original. Si el paso 4 falla,
// la contraseña queda en AUTH_TEST_NEW_PASSWORD: el aviso final lo indica.
// Nunca se imprimen contraseñas, claves temporales ni tokens.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';
import 'package:facturacion_electronica/features/auth/application/password_change_controller.dart';
import 'package:facturacion_electronica/features/auth/application/password_recovery_controller.dart';

import 'auth_live_test.dart' show LiveTestStorage;

void main() {
  final env = Platform.environment;

  final enabled =
      env['AUTH_TEST_ENABLED'] == '1' && env['AUTH003_LIVE_ENABLED'] == '1';

  final matricula = env['AUTH_TEST_MATRICULA'] ?? '';
  final correo = env['AUTH_TEST_EMAIL'] ?? '';
  final original = env['AUTH_TEST_PASSWORD'] ?? '';
  final intermedia = env['AUTH_TEST_NEW_PASSWORD'] ?? '';

  test(
    'AUTH-003 real: recuperación, cambio obligatorio y voluntario',
    () async {
      expect(matricula.trim(), isNotEmpty);
      expect(correo.trim(), isNotEmpty);
      expect(original, isNotEmpty);
      expect(intermedia.length >= 6, isTrue, reason: 'Mínimo 6 caracteres.');
      expect(intermedia != original, isTrue, reason: 'Debe ser distinta.');

      final container = ProviderContainer(
        overrides: [
          apiMatriculaProvider.overrideWithValue(matricula),
          secureStorageServiceProvider.overrideWithValue(LiveTestStorage()),
        ],
      );
      container.listen(passwordRecoveryControllerProvider, (_, _) {});
      container.listen(passwordChangeControllerProvider, (_, _) {});

      final auth = container.read(authControllerProvider.notifier);
      AuthState authState() => container.read(authControllerProvider);

      var passwordIsIntermediate = false;

      try {
        // 1. Recuperación.
        final recovery = container.read(
          passwordRecoveryControllerProvider.notifier,
        );
        await recovery.request(correo: correo);
        final recoveryState = container.read(
          passwordRecoveryControllerProvider,
        );
        expect(
          recoveryState.isSuccess,
          isTrue,
          reason: 'Código: ${recoveryState.errorCode}',
        );
        debugPrint('[AUTH-003 LIVE] 1. Clave temporal recibida.');

        // 2. Login con la clave temporal.
        await recovery.loginWithTemporaryPassword();
        expect(
          authState().status,
          AuthStatus.passwordChangeRequired,
          reason: 'Código: ${authState().errorCode}',
        );
        debugPrint('[AUTH-003 LIVE] 2. Login con debe_cambiar_clave = true.');

        // 3. Cambio obligatorio (sin contraseña actual).
        final change = container.read(
          passwordChangeControllerProvider.notifier,
        );
        final mandatory = await change.submit(
          nueva: intermedia,
          confirmar: intermedia,
        );
        expect(
          mandatory,
          isNotNull,
          reason:
              'Error: ${container.read(passwordChangeControllerProvider).errorCode}',
        );
        passwordIsIntermediate = true;
        debugPrint(
          '[AUTH-003 LIVE] 3. Cambio obligatorio aceptado. '
          'Sesión tras el cambio: ${mandatory!.name}.',
        );

        if (mandatory == PasswordChangeOutcome.reloginRequired) {
          await auth.login(correo: correo, clave: intermedia);
        }
        expect(authState().isAuthenticated, isTrue);

        // 4. Cambio voluntario: restaura la contraseña original.
        final voluntary = await change.submit(
          actual: intermedia,
          nueva: original,
          confirmar: original,
        );
        expect(
          voluntary,
          isNotNull,
          reason:
              'Error: ${container.read(passwordChangeControllerProvider).errorCode}',
        );
        passwordIsIntermediate = false;
        debugPrint(
          '[AUTH-003 LIVE] 4. Cambio voluntario aceptado. '
          'Sesión tras el cambio: ${voluntary!.name}.',
        );

        // 5. Confirmación con la contraseña original.
        if (authState().session != null) {
          await auth.logout();
        }
        await auth.login(correo: correo, clave: original);
        expect(authState().isAuthenticated, isTrue);
        debugPrint('[AUTH-003 LIVE] 5. Login con la contraseña original.');

        await auth.logout();
      } finally {
        if (passwordIsIntermediate) {
          debugPrint(
            '[AUTH-003 LIVE] ATENCIÓN: la contraseña de la cuenta quedó en '
            'AUTH_TEST_NEW_PASSWORD.',
          );
        }

        if (container.read(authControllerProvider).session != null) {
          await container.read(authControllerProvider.notifier).logout();
        }

        container.dispose();
      }
    },
    skip: enabled
        ? false
        : 'Prueba real de AUTH-003 no autorizada (modifica la contraseña).',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
