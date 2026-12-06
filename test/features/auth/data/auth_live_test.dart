import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/secure_storage_service.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

class LiveTestStorage implements SecureStorageService {
  final Map<String, String> _values = {};

  @override
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async {
    return _values[key];
  }

  @override
  Future<void> delete({required String key}) async {
    _values.remove(key);
  }
}

void main() {
  final enabled = Platform.environment['AUTH_TEST_ENABLED'] == '1';

  final shouldRegister = Platform.environment['AUTH_TEST_REGISTER'] == '1';

  final matricula = Platform.environment['AUTH_TEST_MATRICULA'] ?? '';

  final correo = Platform.environment['AUTH_TEST_EMAIL'] ?? '';

  final clave = Platform.environment['AUTH_TEST_PASSWORD'] ?? '';

  test(
    'Ciclo completo de autenticación y sesión real',
    () async {
      expect(matricula.trim().isNotEmpty, isTrue);
      expect(correo.trim().isNotEmpty, isTrue);
      expect(clave.isNotEmpty, isTrue);

      final storage = LiveTestStorage();

      ProviderContainer createContainer() {
        return ProviderContainer(
          overrides: [
            apiMatriculaProvider.overrideWithValue(matricula),
            secureStorageServiceProvider.overrideWithValue(storage),
          ],
        );
      }

      var container = createContainer();

      String? issuedToken;

      bool revocationVerified = false;

      try {
        var controller = container.read(authControllerProvider.notifier);

        if (shouldRegister) {
          await controller.register(
            correo: correo,
            nombre: 'Usuario',
            apellido: 'Prueba',
            clave: clave,
            confirmarClave: clave,
          );

          final registerState = container.read(authControllerProvider);

          expect(
            registerState.status,
            AuthStatus.registered,
            reason: 'Código: ${registerState.errorCode}',
          );

          debugPrint('[QA] Registro exitoso.');
        }

        await controller.login(correo: correo, clave: clave);

        issuedToken = container.read(apiSessionTokenProvider);

        final loginState = container.read(authControllerProvider);

        expect(
          loginState.status,
          anyOf(AuthStatus.authenticated, AuthStatus.passwordChangeRequired),
          reason: 'Código: ${loginState.errorCode}',
        );

        expect(loginState.session, isNotNull);
        expect(loginState.session!.isValid, isTrue);

        expect(issuedToken != null && issuedToken.isNotEmpty, isTrue);

        debugPrint('[QA-001] Login real aprobado.');

        final local = container.read(authLocalDataSourceProvider);

        final savedSession = await local.readSession();

        expect(savedSession, isNotNull);
        expect(savedSession!.isValid, isTrue);
        expect(savedSession.token == issuedToken, isTrue);

        debugPrint('[QA-002] Persistencia local aprobada.');

        final nextContainer = createContainer();

        container.dispose();
        container = nextContainer;

        controller = container.read(authControllerProvider.notifier);

        expect(container.read(apiSessionTokenProvider), isNull);

        expect(
          container.read(authControllerProvider).status,
          AuthStatus.initial,
        );

        debugPrint('[QA-003] Reinicio simulado aprobado.');

        await controller.restoreSession();

        final restoredState = container.read(authControllerProvider);

        expect(
          restoredState.status,
          anyOf(AuthStatus.authenticated, AuthStatus.passwordChangeRequired),
          reason: 'Código: ${restoredState.errorCode}',
        );

        expect(restoredState.session, isNotNull);
        expect(restoredState.session!.isValid, isTrue);

        expect(container.read(apiSessionTokenProvider) == issuedToken, isTrue);

        expect(
          restoredState.requiresPasswordChange,
          loginState.requiresPasswordChange,
        );

        debugPrint('[QA-004] Restauración y validación remota aprobadas.');

        await controller.logout();

        final logoutState = container.read(authControllerProvider);

        expect(
          logoutState.status,
          AuthStatus.initial,
          reason: 'Código: ${logoutState.errorCode}',
        );

        expect(logoutState.session, isNull);

        expect(container.read(apiSessionTokenProvider), isNull);

        expect(
          await container.read(authLocalDataSourceProvider).readSession(),
          isNull,
        );

        debugPrint('[QA-005] Cierre de sesión aprobado.');

        final previousToken = issuedToken!;

        container
            .read(apiSessionTokenProvider.notifier)
            .setToken(previousToken);

        try {
          final dio = container.read(apiClientProvider);

          await dio.get<dynamic>(
            ApiEndpoints.me,
            options: ApiAuth.options(ApiAuthMode.session),
          );

          fail('El servidor continúa aceptando el token anterior.');
        } on DioException catch (error) {
          expect(error.response?.statusCode, 401);

          revocationVerified = true;

          debugPrint('[QA-006] Token anterior rechazado: HTTP 401.');
        } finally {
          container.read(apiSessionTokenProvider.notifier).clear();
        }

        await controller.restoreSession();

        final finalState = container.read(authControllerProvider);

        expect(finalState.status, AuthStatus.initial);
        expect(finalState.session, isNull);
        expect(finalState.isAuthenticated, isFalse);

        expect(container.read(apiSessionTokenProvider), isNull);

        debugPrint('[QA-007] Sesión eliminada correctamente.');

        debugPrint('[AUTH LIVE] Ciclo completo aprobado.');
      } finally {
        try {
          if (!revocationVerified && issuedToken != null) {
            container
                .read(apiSessionTokenProvider.notifier)
                .setToken(issuedToken);

            await container.read(authControllerProvider.notifier).logout();
          }
        } finally {
          try {
            await container.read(authLocalDataSourceProvider).clearSession();
          } finally {
            container.read(apiSessionTokenProvider.notifier).clear();

            container.dispose();
          }
        }
      }
    },
    skip: enabled ? false : 'Prueba de autenticación real no habilitada.',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
