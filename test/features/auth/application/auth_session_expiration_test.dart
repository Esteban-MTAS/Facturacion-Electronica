import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/network/api_client_provider.dart';

import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';

import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';

import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';

class FakeExpirationRemoteDataSource implements AuthSessionRemoteDataSource {
  @override
  Future<void> validateSession({required String token}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const token = '20240000.token_simulado';

  Future<void> withSession(
    Future<void> Function(
      ProviderContainer container,
      AuthController controller,
    )
    run,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});

    final container = ProviderContainer(
      overrides: [
        authSessionRemoteDataSourceProvider.overrideWithValue(
          FakeExpirationRemoteDataSource(),
        ),
      ],
    );

    try {
      final local = container.read(authLocalDataSourceProvider);

      await local.saveSession(
        AuthSession(
          token: token,
          expira: DateTime.now().add(const Duration(hours: 1)),
          debeCambiarClave: false,
          usuario: const AuthUser(
            id: 'usuario-001',
            correo: 'prueba@example.com',
            nombre: 'Usuario',
            apellido: 'Prueba',
            matricula: '20240000',
          ),
        ),
      );

      final controller = container.read(authControllerProvider.notifier);

      await controller.restoreSession();

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await run(container, controller);
    } finally {
      container.dispose();
    }
  }

  group('Expiración e invalidación de sesión', () {
    test('Invalida correctamente el token activo', () async {
      await withSession((container, controller) async {
        await controller.invalidateSession(token: token);

        final state = container.read(authControllerProvider);

        expect(state.status, AuthStatus.failure);
        expect(state.errorCode, 'SESSION_EXPIRED');
        expect(state.isAuthenticated, isFalse);
        expect(state.session, isNull);
        expect(container.read(apiSessionTokenProvider), isNull);

        final local = container.read(authLocalDataSourceProvider);

        expect(await local.readSession(), isNull);
      });
    });

    test('Ignora la invalidación de un token anterior', () async {
      await withSession((container, controller) async {
        await controller.invalidateSession(token: '20240000.token_anterior');

        final state = container.read(authControllerProvider);

        expect(state.isAuthenticated, isTrue);
        expect(container.read(apiSessionTokenProvider), token);

        final local = container.read(authLocalDataSourceProvider);

        expect(await local.readSession(), isNotNull);
      });
    });

    testWidgets('Invalida automáticamente al vencer el temporizador', (
      tester,
    ) async {
      await withSession((container, controller) async {
        await tester.pump(const Duration(hours: 2));
        await tester.pump();

        final state = container.read(authControllerProvider);

        expect(state.status, AuthStatus.failure);
        expect(state.errorCode, 'SESSION_EXPIRED');
        expect(state.isAuthenticated, isFalse);
        expect(container.read(apiSessionTokenProvider), isNull);

        final local = container.read(authLocalDataSourceProvider);

        expect(await local.readSession(), isNull);
      });
    });
  });
}
