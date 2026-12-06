import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

void main() {
  final enabled = Platform.environment['AUTH_TEST_ENABLED'] == '1';

  final shouldRegister = Platform.environment['AUTH_TEST_REGISTER'] == '1';

  final matricula = Platform.environment['AUTH_TEST_MATRICULA'] ?? '';

  final correo = Platform.environment['AUTH_TEST_EMAIL'] ?? '';

  final clave = Platform.environment['AUTH_TEST_PASSWORD'] ?? '';

  test(
    'Registro y autenticación real con la API',
    () async {
      expect(matricula.trim().isNotEmpty, isTrue);
      expect(correo.trim().isNotEmpty, isTrue);
      expect(clave.isNotEmpty, isTrue);

      final container = ProviderContainer(
        overrides: [apiMatriculaProvider.overrideWithValue(matricula)],
      );

      final controller = container.read(authControllerProvider.notifier);

      final dio = container.read(apiClientProvider);

      try {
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

          expect(registerState.registeredUser, isNotNull);

          debugPrint('[AUTH LIVE] Registro exitoso.');
        }

        await controller.login(correo: correo, clave: clave);

        final loginState = container.read(authControllerProvider);

        expect(
          loginState.status,
          anyOf(AuthStatus.authenticated, AuthStatus.passwordChangeRequired),
          reason: 'Código: ${loginState.errorCode}',
        );

        expect(loginState.session, isNotNull);
        expect(loginState.session!.isValid, isTrue);

        final token = container.read(apiSessionTokenProvider);

        expect(token != null && token.isNotEmpty, isTrue);

        debugPrint('[AUTH LIVE] Login exitoso.');
        debugPrint('[AUTH LIVE] Token recibido y validado.');

        debugPrint(
          '[AUTH LIVE] Cambio de clave requerido: '
          '${loginState.requiresPasswordChange}',
        );

        final meResponse = await dio.get<dynamic>(
          ApiEndpoints.me,
          options: ApiAuth.options(ApiAuthMode.session),
        );

        expect(meResponse.statusCode, 200);

        debugPrint('[AUTH LIVE] Usuario autenticado: HTTP 200.');
      } on DioException catch (error) {
        fail(
          'Error HTTP: '
          '${error.response?.statusCode ?? "Sin respuesta"}',
        );
      } finally {
        try {
          final token = container.read(apiSessionTokenProvider);

          if (token != null && token.isNotEmpty) {
            final response = await dio.post<dynamic>(
              ApiEndpoints.logout,
              options: ApiAuth.options(ApiAuthMode.session),
            );

            expect(response.statusCode, inInclusiveRange(200, 299));

            debugPrint('[AUTH LIVE] Sesión de prueba cerrada.');
          }
        } on DioException catch (error) {
          fail(
            'Error al cerrar sesión: '
            '${error.response?.statusCode ?? "Sin respuesta"}',
          );
        } finally {
          container.read(apiSessionTokenProvider.notifier).clear();

          container.dispose();
        }
      }
    },
    skip: enabled ? false : 'Prueba de autenticación real no habilitada.',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
