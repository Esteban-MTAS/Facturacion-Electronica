import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client_provider.dart';

import 'auth_providers.dart';
import 'auth_state.dart';
import 'auth_validators.dart';

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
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

      if (!session.isValid) {
        throw const ApiException(
          message: 'La sesión recibida no es válida.',
          code: 'INVALID_SESSION',
        );
      }

      ref.read(apiSessionTokenProvider.notifier).setToken(session.token);

      state = AuthState(
        status: session.debeCambiarClave
            ? AuthStatus.passwordChangeRequired
            : AuthStatus.authenticated,
        session: session,
        message: session.debeCambiarClave
            ? 'Debes cambiar tu contraseña.'
            : 'Sesión iniciada correctamente.',
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;

      _handleError(error);
    } catch (_) {
      if (!ref.mounted) return;

      _unexpectedFailure();
    }
  }

  void clearFeedback() {
    if (state.isLoading || state.session != null) {
      return;
    }

    state = const AuthState();
  }

  void _validationFailure(String message) {
    state = AuthState(
      status: AuthStatus.failure,
      message: message,
      errorCode: 'VALIDATION_ERROR',
    );
  }

  void _handleError(ApiException error) {
    state = AuthState(
      status: AuthStatus.failure,
      message: error.message,
      errorCode: error.code,
      retryAfter: error.retryAfter,
    );
  }

  void _unexpectedFailure() {
    state = const AuthState(
      status: AuthStatus.failure,
      message: 'Ocurrió un error inesperado.',
      errorCode: 'UNEXPECTED_ERROR',
    );
  }
}
