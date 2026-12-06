import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/core/constants/api_endpoints.dart';
import 'package:facturacion_electronica/core/network/api_auth_mode.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_controller.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_state.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_local_data_source.dart';

import '../../../support/auth_test_doubles.dart';

/// Instancia de la aplicación sobre un almacenamiento compartido. Crear una
/// nueva instancia con el mismo almacenamiento simula un reinicio.
class AppInstance {
  final ProviderContainer container;
  final RecordingAdapter adapter;

  AppInstance(ControllableSecureStorage storage)
    : adapter = RecordingAdapter(),
      container = ProviderContainer(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          apiMatriculaProvider.overrideWithValue('20240000'),
        ],
      ) {
    container.read(apiClientProvider).httpClientAdapter = adapter;
    adapter.readGlobalToken = () => container.read(apiSessionTokenProvider);
  }

  AuthController get controller =>
      container.read(authControllerProvider.notifier);

  AuthState get state => container.read(authControllerProvider);

  String? get globalToken => container.read(apiSessionTokenProvider);

  AuthLocalDataSource get local => container.read(authLocalDataSourceProvider);

  Dio get dio => container.read(apiClientProvider);

  void dispose() => container.dispose();
}

void main() {
  late ControllableSecureStorage storage;
  final instances = <AppInstance>[];

  AppInstance start() {
    final instance = AppInstance(storage);
    instances.add(instance);
    return instance;
  }

  Future<AppInstance> startAuthenticated({String token = fakeToken}) async {
    final app = start();

    await app.local.saveSession(fakeSession(token: token));
    await app.controller.restoreSession();

    expect(app.state.isAuthenticated, isTrue);

    app.adapter.requests.clear();

    return app;
  }

  Future<void> writeMarker({
    required String token,
    required bool remoteConfirmed,
    Duration validFor = const Duration(hours: 1),
  }) {
    return storage.write(
      key: AuthLocalDataSource.pendingTerminationKey,
      value: jsonEncode({
        'token': token,
        'expira': DateTime.now().add(validFor).toUtc().toIso8601String(),
        'remote_confirmed': remoteConfirmed,
      }),
    );
  }

  setUp(() {
    storage = ControllableSecureStorage();
  });

  tearDown(() {
    for (final instance in instances) {
      instance.dispose();
    }
    instances.clear();
  });

  group('SEC-003: exposición temporal del token', () {
    test('El token no se publica mientras /auth/me está en curso', () async {
      final app = start();

      await app.local.saveSession(fakeSession());

      app.adapter.gate = Completer<void>();

      final restoring = app.controller.restoreSession();

      await app.adapter.started.future;

      try {
        expect(app.state.isLoading, isTrue);
        expect(app.globalToken, isNull);

        final validation = app.adapter.requestsTo(ApiEndpoints.me).single;

        expect(validation.authorization, fakeToken);
        expect(validation.explicitSession, isTrue);
        expect(validation.explicitTokenInExtra, isFalse);
        expect(validation.globalTokenAtSend, isNull);

        // Otro módulo intenta usar la sesión durante la restauración.
        await expectLater(
          app.dio.get<dynamic>(
            '/clientes',
            options: ApiAuth.options(ApiAuthMode.session),
          ),
          throwsA(isA<DioException>()),
        );

        expect(app.adapter.requestsTo('/clientes'), isEmpty);
      } finally {
        app.adapter.gate!.complete();
      }

      await restoring;

      expect(app.state.isAuthenticated, isTrue);
      expect(app.globalToken, fakeToken);
    });

    test('Una sesión rechazada nunca llega a publicarse', () async {
      final app = start();

      await app.local.saveSession(fakeSession());

      app.adapter.statusByPath[ApiEndpoints.me] = 401;

      await app.controller.restoreSession();

      expect(app.state.errorCode, 'SESSION_EXPIRED');
      expect(app.globalToken, isNull);
      expect(
        app.adapter.requests.every((r) => r.globalTokenAtSend == null),
        isTrue,
      );
      expect(storage.values, isEmpty);
    });

    test('Sin conexión conserva la sesión y no publica el token', () async {
      final app = start();

      await app.local.saveSession(fakeSession());

      app.adapter.failConnection = true;

      await app.controller.restoreSession();

      expect(app.state.status, AuthStatus.failure);
      expect(app.state.isAuthenticated, isFalse);
      expect(app.globalToken, isNull);
      expect(await app.local.readSession(), isNotNull);

      app.adapter.failConnection = false;

      await app.controller.restoreSession();

      expect(app.state.isAuthenticated, isTrue);
    });

    test('El logout retira el token global antes de revocarlo', () async {
      final app = await startAuthenticated();

      app.adapter.gate = Completer<void>();
      app.adapter.started = Completer<void>();

      final loggingOut = app.controller.logout();

      await app.adapter.started.future;

      try {
        expect(app.globalToken, isNull);
        expect(app.state.session, isNull);

        final revocation = app.adapter.requestsTo(ApiEndpoints.logout).single;

        expect(revocation.method, 'POST');
        expect(revocation.authorization, fakeToken);
        expect(revocation.explicitSession, isTrue);
        expect(revocation.globalTokenAtSend, isNull);
      } finally {
        app.adapter.gate!.complete();
      }

      await loggingOut;

      expect(app.state.status, AuthStatus.initial);
      expect(storage.values, isEmpty);
    });

    test(
      'Restaurar con cambio de contraseña obligatorio no da acceso',
      () async {
        final app = start();

        await app.local.saveSession(fakeSession(debeCambiarClave: true));

        await app.controller.restoreSession();

        expect(app.state.requiresPasswordChange, isTrue);
        expect(app.state.isAuthenticated, isFalse);
      },
    );
  });

  group('SEC-002: cierre pendiente persistente', () {
    test('Un borrado fallido no permite restaurar tras reiniciar', () async {
      final app = await startAuthenticated();

      storage.failDeleteKeys.add(AuthLocalDataSource.sessionKey);

      await app.controller.logout();

      expect(app.state.errorCode, 'SESSION_STORAGE_ERROR');
      expect(app.globalToken, isNull);
      expect(
        storage.values.keys,
        containsAll([
          AuthLocalDataSource.sessionKey,
          AuthLocalDataSource.pendingTerminationKey,
        ]),
      );

      app.dispose();
      instances.remove(app);

      // Reinicio con el almacenamiento todavía averiado.
      final restarted = start();

      await restarted.controller.restoreSession();

      expect(restarted.state.status, AuthStatus.failure);
      expect(restarted.state.errorCode, 'SESSION_CLEANUP_PENDING');
      expect(restarted.state.isAuthenticated, isFalse);
      expect(restarted.globalToken, isNull);
      expect(restarted.adapter.requestsTo(ApiEndpoints.me), isEmpty);
      // La revocación ya se había confirmado: no se repite.
      expect(restarted.adapter.requestsTo(ApiEndpoints.logout), isEmpty);

      // El almacenamiento se recupera: el siguiente arranque limpia todo.
      storage.failDeleteKeys.clear();

      final recovered = start();

      await recovered.controller.restoreSession();

      expect(recovered.state.status, AuthStatus.initial);
      expect(recovered.state.isAuthenticated, isFalse);
      expect(storage.values, isEmpty);
    });

    test('Completa un logout interrumpido por un cierre inesperado', () async {
      // Estado tras un cierre de la aplicación justo después de registrar la
      // marca y antes de eliminar la sesión o revocar el token.
      final app = start();

      await app.local.saveSession(fakeSession());
      await writeMarker(token: fakeToken, remoteConfirmed: false);

      await app.controller.restoreSession();

      expect(app.adapter.requestsTo(ApiEndpoints.me), isEmpty);

      final revocation = app.adapter.requestsTo(ApiEndpoints.logout).single;

      expect(revocation.authorization, fakeToken);
      expect(revocation.globalTokenAtSend, isNull);
      expect(app.state.isAuthenticated, isFalse);
      expect(app.globalToken, isNull);
      expect(storage.values, isEmpty);
    });

    test('Descarta una marca expirada sin consumir la red', () async {
      final app = start();

      await writeMarker(
        token: fakeOldToken,
        remoteConfirmed: false,
        validFor: const Duration(hours: -1),
      );

      await app.controller.restoreSession();

      expect(app.adapter.requests, isEmpty);
      expect(storage.values, isEmpty);
      expect(app.state.status, AuthStatus.initial);
    });

    test('Una marca de un token anterior no bloquea la sesión nueva', () async {
      final app = start();

      await app.local.saveSession(fakeSession());
      await writeMarker(token: fakeOldToken, remoteConfirmed: false);

      await app.controller.restoreSession();

      expect(
        app.adapter.requestsTo(ApiEndpoints.logout).single.authorization,
        fakeOldToken,
      );
      expect(app.state.isAuthenticated, isTrue);
      expect(app.globalToken, fakeToken);
      expect(
        storage.values.containsKey(AuthLocalDataSource.pendingTerminationKey),
        isFalse,
      );
    });

    test('Una marca ilegible bloquea cualquier restauración', () async {
      final app = start();

      await app.local.saveSession(fakeSession());
      await storage.write(
        key: AuthLocalDataSource.pendingTerminationKey,
        value: '{marca dañada',
      );

      await app.controller.restoreSession();

      expect(app.state.isAuthenticated, isFalse);
      expect(app.adapter.requests, isEmpty);
      expect(storage.values, isEmpty);
    });

    test('Informa cuando fallan el almacenamiento y el servidor', () async {
      final app = await startAuthenticated();

      storage.failAllWrites = true;
      storage.failAllDeletes = true;
      app.adapter.statusByPath[ApiEndpoints.logout] = 503;

      await app.controller.logout();

      expect(app.state.status, AuthStatus.failure);
      expect(app.state.errorCode, 'SESSION_CLEANUP_INCOMPLETE');
      expect(app.state.session, isNull);
      expect(app.globalToken, isNull);
    });

    test('Revocación confirmada con almacenamiento averiado', () async {
      final app = await startAuthenticated();

      storage.failAllWrites = true;
      storage.failAllDeletes = true;

      await app.controller.logout();

      expect(app.state.errorCode, 'SESSION_CLEANUP_INCOMPLETE');
      expect(app.state.message, contains('cerrada en el servidor'));
      expect(app.adapter.requestsTo(ApiEndpoints.logout), hasLength(1));
    });

    test(
      'Logout tras restauración sin conexión revoca la sesión guardada',
      () async {
        final app = start();

        await app.local.saveSession(fakeSession());

        app.adapter.failConnection = true;
        await app.controller.restoreSession();
        app.adapter.failConnection = false;

        expect(app.state.session, isNull);

        await app.controller.logout();

        expect(
          app.adapter.requestsTo(ApiEndpoints.logout).single.authorization,
          fakeToken,
        );
        expect(app.state.status, AuthStatus.initial);
        expect(storage.values, isEmpty);
      },
    );

    test('Reinicio después del logout no recupera la sesión', () async {
      final app = await startAuthenticated();

      await app.controller.logout();

      final restarted = start();

      await restarted.controller.restoreSession();

      expect(restarted.state.session, isNull);
      expect(restarted.adapter.requests, isEmpty);
    });
  });

  group('HTTP 401 concurrente', () {
    test('Varias respuestas 401 simultáneas invalidan una sola vez', () async {
      final app = await startAuthenticated();

      for (final path in ['/clientes', '/productos', '/facturas']) {
        app.adapter.statusByPath[path] = 401;
      }

      storage.writes.clear();

      final requests = ['/clientes', '/productos', '/facturas'].map(
        (path) => app.dio
            .get<dynamic>(path, options: ApiAuth.options(ApiAuthMode.session))
            .then<void>((_) {}, onError: (_) {}),
      );

      await Future.wait(requests);

      expect(app.state.errorCode, 'SESSION_EXPIRED');
      expect(app.globalToken, isNull);
      expect(storage.values, isEmpty);
      expect(
        storage.writes
            .where((key) => key == AuthLocalDataSource.pendingTerminationKey)
            .length,
        1,
      );
    });
  });
}
