import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_lifecycle_observer.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_route_guard.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';
import 'package:facturacion_electronica/features/auth/presentation/widgets/auth_session_scope.dart';

import '../../../support/auth_test_doubles.dart';

class CountingSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  int calls = 0;

  @override
  Future<void> validateSession({required String token}) async {
    calls++;
  }
}

void main() {
  group('Observador del ciclo de vida', () {
    test('Solo revisa la sesión al regresar a primer plano', () async {
      var checks = 0;

      final observer = AuthLifecycleObserver(
        onResumed: () async {
          checks++;
        },
      );

      observer.didChangeAppLifecycleState(AppLifecycleState.inactive);
      observer.didChangeAppLifecycleState(AppLifecycleState.paused);
      observer.didChangeAppLifecycleState(AppLifecycleState.hidden);

      expect(checks, 0);

      observer.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(checks, 1);
    });
  });

  group('AuthSessionScope', () {
    late ControllableSecureStorage storage;
    late CountingSessionRemoteDataSource remote;
    late ProviderContainer container;

    setUp(() {
      storage = ControllableSecureStorage();
      remote = CountingSessionRemoteDataSource();

      container = ProviderContainer(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authSessionRemoteDataSourceProvider.overrideWithValue(remote),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    Future<void> pumpScope(WidgetTester tester) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AuthSessionScope(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox.shrink(),
            ),
          ),
        ),
      );

      await tester.pump();
    }

    testWidgets('Restaura automáticamente la sesión al montarse', (
      tester,
    ) async {
      await tester.runAsync(
        () => container
            .read(authLocalDataSourceProvider)
            .saveSession(fakeSession()),
      );

      await pumpScope(tester);
      await tester.runAsync(() => container.read(authBootstrapProvider.future));
      await tester.pump();

      expect(remote.calls, 1);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      await tester.pump();

      expect(remote.calls, 1);

      // Retira el temporizador de expiración antes de terminar la prueba.
      await tester.runAsync(
        () => container
            .read(authControllerProvider.notifier)
            .invalidateSession(token: fakeToken),
      );
    });

    testWidgets('Al regresar del segundo plano detecta la expiración', (
      tester,
    ) async {
      await tester.runAsync(
        () => container
            .read(authLocalDataSourceProvider)
            .saveSession(fakeSession(validFor: const Duration(seconds: 1))),
      );

      await pumpScope(tester);
      await tester.runAsync(() => container.read(authBootstrapProvider.future));

      expect(container.read(authControllerProvider).isAuthenticated, isTrue);

      // Pasa el tiempo real sin que el temporizador (en tiempo simulado) se
      // ejecute, como ocurre con la aplicación suspendida.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();

      final state = container.read(authControllerProvider);

      expect(state.errorCode, 'SESSION_EXPIRED');
      expect(state.session, isNull);
      expect(container.read(apiSessionTokenProvider), isNull);
      expect(storage.values, isEmpty);
    });
  });
}
