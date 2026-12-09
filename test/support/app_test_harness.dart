// Arnés para pruebas de widget de la aplicación completa.
//
// Sustituye el almacenamiento seguro y las fuentes remotas de autenticación
// por dobles en memoria: ninguna prueba realiza llamadas reales a la API.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:facturacion_electronica/app/app.dart';
import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/core/network/api_client_provider.dart';
import 'package:facturacion_electronica/core/storage/storage_providers.dart';
import 'package:facturacion_electronica/features/auth/application/auth_providers.dart';
import 'package:facturacion_electronica/features/auth/data/datasources/auth_session_remote_data_source.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_session.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/auth_user.dart';
import 'package:facturacion_electronica/features/auth/domain/entities/password_reset.dart';
import 'package:facturacion_electronica/features/auth/domain/repositories/auth_repository.dart';

import 'auth_test_doubles.dart';
import 'module_test_doubles.dart';

class FakeAuthRepository implements AuthRepository {
  int loginCalls = 0;
  int registerCalls = 0;

  ApiException? loginFailure;
  ApiException? registerFailure;

  bool debeCambiarClave = false;

  @override
  Future<AuthUser> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
  }) async {
    registerCalls++;

    if (registerFailure != null) {
      throw registerFailure!;
    }

    return fakeSession().usuario;
  }

  @override
  Future<AuthSession> login({
    required String correo,
    required String clave,
  }) async {
    loginCalls++;

    if (loginFailure != null) {
      throw loginFailure!;
    }

    return fakeSession(debeCambiarClave: debeCambiarClave);
  }

  // AUTH-003: recuperación y cambio de contraseña.

  int resetCalls = 0;
  ApiException? resetFailure;
  Completer<void>? resetGate;

  int changeCalls = 0;
  ApiException? changeFailure;
  Completer<void>? changeGate;
  String? lastChangeToken;
  String? lastChangeNueva;
  String? lastChangeActual;

  @override
  Future<PasswordReset> resetPassword({required String correo}) async {
    resetCalls++;

    final gate = resetGate;

    if (gate != null) {
      await gate.future;
    }

    if (resetFailure != null) {
      throw resetFailure!;
    }

    return const PasswordReset(
      mensaje: 'Clave temporal generada.',
      claveTemporal: fakeTemporaryPassword,
    );
  }

  @override
  Future<void> changePassword({
    required String token,
    required String nueva,
    String? actual,
  }) async {
    changeCalls++;
    lastChangeToken = token;
    lastChangeNueva = nueva;
    lastChangeActual = actual;

    final gate = changeGate;

    if (gate != null) {
      await gate.future;
    }

    if (changeFailure != null) {
      throw changeFailure!;
    }
  }
}

class FakeSessionRemoteDataSource implements AuthSessionRemoteDataSource {
  int calls = 0;

  ApiException? failure;

  @override
  Future<void> validateSession({required String token}) async {
    calls++;

    if (failure != null) {
      throw failure!;
    }
  }
}

class FakeLogoutRemote implements AuthLogoutRemoteDataSource {
  final List<String> revokedTokens = [];

  ApiException? failure;

  @override
  Future<void> logout({required String token}) async {
    revokedTokens.add(token);

    if (failure != null) {
      throw failure!;
    }
  }
}

class AppTestHarness {
  /// Overrides adicionales de otros módulos (por ejemplo, videos).
  final List<Override> extraOverrides;

  AppTestHarness({this.extraOverrides = const []});

  final storage = ControllableSecureStorage();
  final repository = FakeAuthRepository();
  final sessionRemote = FakeSessionRemoteDataSource();
  final logoutRemote = FakeLogoutRemote();

  /// Productos, historial, dashboard, noticias, foro, perfil, Mi empresa y
  /// tasas en memoria.
  final modules = ModuleTestDoubles();

  late final ProviderContainer container = ProviderContainer(
    retry: noAutomaticRetry,
    overrides: [
      apiMatriculaProvider.overrideWithValue('20240000'),
      secureStorageServiceProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repository),
      authSessionRemoteDataSourceProvider.overrideWithValue(sessionRemote),
      authLogoutRemoteDataSourceProvider.overrideWithValue(logoutRemote),
      ...modules.overrides,
      ...extraOverrides,
    ],
  );

  Future<void> saveStoredSession(AuthSession session) {
    return container.read(authLocalDataSourceProvider).saveSession(session);
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FacturacionApp(),
      ),
    );

    await tester.pumpAndSettle();
  }

  /// Desmonta la aplicación y libera el contenedor, cancelando el
  /// temporizador de expiración de la sesión.
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  }
}
