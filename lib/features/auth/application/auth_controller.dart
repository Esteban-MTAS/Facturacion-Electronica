import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';

import '../data/datasources/auth_local_data_source.dart';
import '../domain/entities/auth_session.dart';

import 'auth_providers.dart';
import 'auth_state.dart';
import 'auth_validators.dart';
import 'session_termination_service.dart';

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Resultado de aplicar un cambio de contraseña confirmado por el servidor.
enum PasswordChangeOutcome {
  /// La sesión sigue activa y ya no exige el cambio.
  sessionKept,

  /// El servidor cerró la sesión: hay que iniciar sesión de nuevo.
  reloginRequired,

  /// La sesión cambió mientras tanto (logout, 401 o expiración).
  sessionChanged,
}

class AuthController extends Notifier<AuthState> {
  Timer? _expirationTimer;

  @override
  AuthState build() {
    final dispatcher = ref.read(apiSessionInvalidationDispatcherProvider);

    final detach = dispatcher.attach(
      (token) => invalidateSession(token: token),
    );

    ref.onDispose(detach);

    ref.onDispose(_cancelExpirationTimer);

    return const AuthState();
  }

  Future<void> register({
    required String correo,
    required String nombre,
    required String apellido,
    required String clave,
    required String confirmarClave,
  }) async {
    if (state.isLoading || state.session != null) {
      return;
    }

    final validationError =
        AuthValidators.correo(correo) ??
        AuthValidators.nombre(nombre) ??
        AuthValidators.apellido(apellido) ??
        AuthValidators.claveRegistro(clave) ??
        AuthValidators.confirmarClave(confirmarClave, clave);

    if (validationError != null) {
      _validationFailure(validationError);
      return;
    }

    state = const AuthState(status: AuthStatus.loading);

    try {
      final repository = ref.read(authRepositoryProvider);

      final user = await repository.register(
        correo: correo.trim(),
        nombre: nombre.trim(),
        apellido: apellido.trim(),
        clave: clave,
      );

      if (!ref.mounted) return;

      state = AuthState(
        status: AuthStatus.registered,
        registeredUser: user,
        message: 'Usuario registrado correctamente.',
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;

      _handleError(error);
    } catch (_) {
      if (!ref.mounted) return;

      _unexpectedFailure();
    }
  }

  Future<void> login({required String correo, required String clave}) async {
    if (state.isLoading || state.session != null) {
      return;
    }

    final validationError =
        AuthValidators.correo(correo) ?? AuthValidators.claveLogin(clave);

    if (validationError != null) {
      _validationFailure(validationError);
      return;
    }

    state = const AuthState(status: AuthStatus.loading);

    try {
      final repository = ref.read(authRepositoryProvider);

      final session = await repository.login(
        correo: correo.trim(),
        clave: clave,
      );

      if (!ref.mounted) return;

      if (!session.isValid || session.token.trim().isEmpty) {
        throw const ApiException(
          message: 'La sesión recibida no es válida.',
          code: 'INVALID_SESSION',
        );
      }

      final localDataSource = ref.read(authLocalDataSourceProvider);
      final termination = ref.read(sessionTerminationServiceProvider);

      try {
        await localDataSource.saveSession(session);
      } catch (_) {
        // SEC-001: el servidor emitió un token que no se pudo guardar de forma
        // segura. Se revoca y nunca se activa la sesión.
        final result = await termination.terminate(
          token: session.token,
          expira: session.expira,
          revokeRemote: true,
        );

        if (!ref.mounted) return;

        state = AuthState(
          status: AuthStatus.failure,
          errorCode: 'SESSION_STORAGE_ERROR',
          message: result.remoteConfirmed
              ? 'No fue posible guardar la sesión de forma segura. '
                    'La sesión fue cerrada en el servidor.'
              : 'No fue posible guardar la sesión de forma segura ni '
                    'confirmar su cierre en el servidor.',
        );

        return;
      }

      if (!ref.mounted) return;

      // Si la sesión expiró entre el guardado y la activación, el
      // temporizador se dispara de inmediato y la invalida.
      _activateSession(session, message: 'Sesión iniciada correctamente.');
    } on ApiException catch (error) {
      if (!ref.mounted) return;

      _handleError(error);
    } catch (_) {
      if (!ref.mounted) return;

      _unexpectedFailure();
    }
  }

  Future<void> restoreSession() async {
    if (state.isLoading || state.session != null) {
      return;
    }

    state = const AuthState(status: AuthStatus.loading);

    // SEC-003: ningún token queda publicado durante la restauración.
    ref.read(apiSessionTokenProvider.notifier).clear();

    final localDataSource = ref.read(authLocalDataSourceProvider);
    final termination = ref.read(sessionTerminationServiceProvider);

    final PendingTermination? pending;
    final AuthSession? session;

    try {
      pending = await localDataSource.readPendingTermination();
      session = await localDataSource.readSession();
    } catch (_) {
      if (!ref.mounted) return;

      _storageFailure(canRetryRestore: true);
      return;
    }

    if (!ref.mounted) return;

    // SEC-002: un cierre pendiente bloquea la restauración de su sesión.
    if (pending != null) {
      final resolution = await termination.resumePending(
        pending: pending,
        storedToken: session?.token,
      );

      if (!ref.mounted) return;

      if (resolution.blockedStoredSession) {
        state = resolution.completed
            ? const AuthState(
                message: 'Se completó un cierre de sesión pendiente.',
              )
            : const AuthState(
                status: AuthStatus.failure,
                errorCode: 'SESSION_CLEANUP_PENDING',
                message:
                    'Hay un cierre de sesión pendiente. Inicia sesión '
                    'nuevamente.',
              );

        return;
      }
    }

    if (session == null) {
      state = const AuthState();
      return;
    }

    try {
      final remoteDataSource = ref.read(authSessionRemoteDataSourceProvider);

      await remoteDataSource.validateSession(token: session.token);

      if (!ref.mounted) return;

      if (!session.isValid) {
        throw const ApiException(
          message: 'Tu sesión ha expirado.',
          code: 'INVALID_SESSION',
        );
      }

      _activateSession(session, message: 'Sesión restaurada correctamente.');
    } on ApiException catch (error) {
      if (!ref.mounted) return;

      if (error.sessionInvalid ||
          error.statusCode == 401 ||
          error.code == 'INVALID_SESSION') {
        final result = await termination.terminate(
          token: session.token,
          expira: session.expira,
          revokeRemote: false,
        );

        if (!ref.mounted) return;

        if (result.cleanupIncomplete) {
          _storageFailure();
          return;
        }

        _sessionExpired();
        return;
      }

      // Error temporal (red, 429, 5xx): la sesión se conserva para reintentar.
      _handleError(error, canRetryRestore: true);
    } catch (_) {
      if (!ref.mounted) return;

      _unexpectedFailure(canRetryRestore: true);
    }
  }

  Future<void> logout() async {
    if (state.isLoading) {
      return;
    }

    final session = state.session;
    final globalToken = ref.read(apiSessionTokenProvider);

    // SEC-003: el token deja de estar disponible para otros módulos antes de
    // cualquier operación asíncrona.
    ref.read(apiSessionTokenProvider.notifier).clear();
    _cancelExpirationTimer();

    state = const AuthState(status: AuthStatus.loading);

    final localDataSource = ref.read(authLocalDataSourceProvider);
    final termination = ref.read(sessionTerminationServiceProvider);

    var token = (session?.token ?? globalToken)?.trim() ?? '';
    var expira = session?.expira;

    if (token.isEmpty) {
      // Sin sesión activa (por ejemplo, tras una restauración fallida sin
      // conexión), también se revoca la sesión que siga almacenada.
      try {
        final stored = await localDataSource.readSession();

        if (stored != null) {
          token = stored.token.trim();
          expira = stored.expira;
        }
      } catch (_) {
        // Se intentará igualmente eliminar la sesión almacenada.
      }

      if (!ref.mounted) return;
    }

    final hasToken = token.isNotEmpty;

    final result = await termination.terminate(
      token: token,
      expira: expira ?? DateTime.now().add(const Duration(days: 1)),
      revokeRemote: hasToken,
    );

    if (!ref.mounted) return;

    if (result.cleanupIncomplete) {
      state = AuthState(
        status: AuthStatus.failure,
        errorCode: 'SESSION_CLEANUP_INCOMPLETE',
        message: result.remoteConfirmed
            ? 'La sesión fue cerrada en el servidor, pero no se pudo '
                  'eliminar del dispositivo.'
            : 'No se pudo eliminar la sesión del dispositivo ni confirmar su '
                  'cierre en el servidor.',
      );

      return;
    }

    if (!result.localCleared) {
      state = AuthState(
        status: AuthStatus.failure,
        errorCode: 'SESSION_STORAGE_ERROR',
        message: result.remoteUnconfirmed
            ? 'No se pudo eliminar la sesión almacenada ni confirmar su '
                  'cierre en el servidor. No se restaurará.'
            : 'El acceso fue bloqueado. La sesión almacenada se eliminará '
                  'en el próximo inicio.',
      );

      return;
    }

    if (result.remoteUnconfirmed) {
      state = const AuthState(
        status: AuthStatus.failure,
        message:
            'Sesión local cerrada. No fue posible confirmar el cierre en el '
            'servidor.',
        errorCode: 'LOGOUT_REMOTE_ERROR',
      );

      return;
    }

    state = AuthState(
      status: AuthStatus.initial,
      message: hasToken
          ? 'Sesión cerrada correctamente.'
          : 'Sesión local eliminada.',
    );
  }

  Future<void> checkSessionExpiration() async {
    final session = state.session;

    if (session == null) {
      return;
    }

    if (session.isExpired) {
      await invalidateSession(token: session.token.trim());
    }
  }

  Future<void> invalidateSession({required String token}) async {
    if (!ref.mounted) return;

    final session = state.session;

    if (session == null ||
        session.token.trim() != token ||
        ref.read(apiSessionTokenProvider) != token) {
      return;
    }

    _cancelExpirationTimer();

    final termination = ref.read(sessionTerminationServiceProvider);

    state = const AuthState(status: AuthStatus.loading);

    ref.read(apiSessionTokenProvider.notifier).clear();

    // El token ya fue rechazado (401) o expiró: no se revoca en remoto.
    final result = await termination.terminate(
      token: session.token,
      expira: session.expira,
      revokeRemote: false,
    );

    if (!ref.mounted) return;

    if (result.cleanupIncomplete) {
      _storageFailure();
      return;
    }

    _sessionExpired();
  }

  /// Aplica un cambio de contraseña que el servidor ya confirmó (HTTP 200 de
  /// `POST /auth/cambiar-clave`).
  ///
  /// El contrato no indica si la sesión sigue siendo válida después del
  /// cambio ni devuelve un token nuevo, así que se comprueba con
  /// `GET /auth/me` usando el token de forma explícita:
  /// - 200, o un error temporal (red, 429, 5xx): la sesión se conserva sin la
  ///   obligación de cambio y se actualiza la copia guardada;
  /// - 401: el servidor cerró la sesión; se elimina del dispositivo y se pide
  ///   iniciar sesión con la nueva contraseña.
  ///
  /// Durante la comprobación el estado no cambia, para no provocar
  /// redirecciones intermedias.
  Future<PasswordChangeOutcome> applyPasswordChange({
    required String token,
  }) async {
    final session = state.session;

    if (session == null || session.token.trim() != token.trim()) {
      return PasswordChangeOutcome.sessionChanged;
    }

    var stillValid = true;

    try {
      await ref
          .read(authSessionRemoteDataSourceProvider)
          .validateSession(token: session.token);
    } on ApiException catch (error) {
      if (error.sessionInvalid || error.statusCode == 401) {
        stillValid = false;
      }
    } catch (_) {
      // Sin respuesta concluyente: se conserva la sesión. Si el servidor la
      // hubiera cerrado, la siguiente solicitud recibirá 401 y la
      // invalidación global llevará al login.
    }

    if (!ref.mounted || state.session?.token != session.token) {
      return PasswordChangeOutcome.sessionChanged;
    }

    if (!stillValid) {
      _cancelExpirationTimer();
      ref.read(apiSessionTokenProvider.notifier).clear();

      final result = await ref
          .read(sessionTerminationServiceProvider)
          .terminate(
            token: session.token,
            expira: session.expira,
            revokeRemote: false,
          );

      if (!ref.mounted) return PasswordChangeOutcome.reloginRequired;

      if (result.cleanupIncomplete) {
        _storageFailure();
      } else {
        state = const AuthState(
          message:
              'Contraseña actualizada. Inicia sesión con tu nueva contraseña.',
        );
      }

      return PasswordChangeOutcome.reloginRequired;
    }

    final updated = session.withoutPasswordChange();

    try {
      await ref.read(authLocalDataSourceProvider).saveSession(updated);
    } catch (_) {
      // La copia guardada conserva `debe_cambiar_clave`: en el próximo
      // arranque se volvería a pedir el cambio. No compromete la seguridad.
      if (kDebugMode) {
        debugPrint('[AUTH] No se pudo actualizar la sesión guardada.');
      }
    }

    if (!ref.mounted || state.session?.token != session.token) {
      return PasswordChangeOutcome.sessionChanged;
    }

    _activateSession(updated, message: 'Contraseña actualizada correctamente.');

    return PasswordChangeOutcome.sessionKept;
  }

  /// Tras un HTTP 401 de `POST /auth/cambiar-clave`, decide si el rechazo se
  /// debe a la sesión o a los datos enviados (por ejemplo, la contraseña
  /// actual), comprobando la sesión con `GET /auth/me`.
  ///
  /// Devuelve `true` si la sesión sigue activa. Si el servidor la rechaza, se
  /// invalida como cualquier otro 401 y el guard lleva al login.
  Future<bool> verifySessionAfterPasswordRejection({
    required String token,
  }) async {
    final session = state.session;

    if (session == null || session.token.trim() != token.trim()) {
      return false;
    }

    try {
      await ref
          .read(authSessionRemoteDataSourceProvider)
          .validateSession(token: session.token);
    } on ApiException catch (error) {
      if (error.sessionInvalid || error.statusCode == 401) {
        await invalidateSession(token: session.token.trim());
        return false;
      }
    } catch (_) {
      // Error temporal: no hay motivo para cerrar la sesión.
    }

    return ref.mounted && state.session?.token == session.token;
  }

  void _scheduleExpiration(AuthSession session) {
    _cancelExpirationTimer();

    final remaining = session.expira.difference(DateTime.now());

    final token = session.token.trim();

    _expirationTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () {
        if (!ref.mounted) return;

        unawaited(invalidateSession(token: token));
      },
    );
  }

  void _cancelExpirationTimer() {
    _expirationTimer?.cancel();
    _expirationTimer = null;
  }

  void _activateSession(AuthSession session, {required String message}) {
    ref.read(apiSessionTokenProvider.notifier).setToken(session.token);

    state = AuthState(
      status: session.debeCambiarClave
          ? AuthStatus.passwordChangeRequired
          : AuthStatus.authenticated,
      session: session,
      message: session.debeCambiarClave
          ? 'Debes cambiar tu contraseña.'
          : message,
    );

    _scheduleExpiration(session);
  }

  void clearFeedback() {
    if (state.isLoading || state.session != null) {
      return;
    }

    state = const AuthState();
  }

  void _sessionExpired() {
    state = const AuthState(
      status: AuthStatus.failure,
      message: 'Tu sesión ha expirado. Inicia sesión nuevamente.',
      errorCode: 'SESSION_EXPIRED',
    );
  }

  void _validationFailure(String message) {
    state = AuthState(
      status: AuthStatus.failure,
      message: message,
      errorCode: 'VALIDATION_ERROR',
    );
  }

  void _storageFailure({bool canRetryRestore = false}) {
    state = AuthState(
      status: AuthStatus.failure,
      message: 'No fue posible acceder al almacenamiento seguro.',
      errorCode: 'SESSION_STORAGE_ERROR',
      canRetryRestore: canRetryRestore,
    );
  }

  void _handleError(ApiException error, {bool canRetryRestore = false}) {
    state = AuthState(
      status: AuthStatus.failure,
      message: error.message,
      errorCode: error.code,
      retryAfter: error.retryAfter,
      canRetryRestore: canRetryRestore,
    );
  }

  void _unexpectedFailure({bool canRetryRestore = false}) {
    state = AuthState(
      status: AuthStatus.failure,
      message: 'Ocurrió un error inesperado.',
      errorCode: 'UNEXPECTED_ERROR',
      canRetryRestore: canRetryRestore,
    );
  }

  @visibleForTesting
  bool get hasExpirationTimer => _expirationTimer != null;
}
