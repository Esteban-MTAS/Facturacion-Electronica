import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error_handler.dart';
import '../../../core/errors/api_exception.dart';
import 'auth_controller.dart';
import 'auth_providers.dart';
import 'auth_validators.dart';

enum PasswordChangeStatus { idle, loading, success, failure }

/// Estado del formulario de cambio de contraseña.
///
/// Es independiente de `AuthState`: la carga y los errores del formulario no
/// deben alterar el acceso (lo que provocaría redirecciones). Las
/// contraseñas nunca se guardan aquí.
class PasswordChangeState {
  final PasswordChangeStatus status;
  final String? message;
  final String? errorCode;
  final int? retryAfter;

  const PasswordChangeState({
    this.status = PasswordChangeStatus.idle,
    this.message,
    this.errorCode,
    this.retryAfter,
  });

  bool get isLoading => status == PasswordChangeStatus.loading;

  bool get hasError => status == PasswordChangeStatus.failure;
}

final passwordChangeControllerProvider =
    NotifierProvider.autoDispose<PasswordChangeController, PasswordChangeState>(
      PasswordChangeController.new,
    );

/// Cambio de contraseña (`POST /auth/cambiar-clave`), obligatorio o
/// voluntario.
class PasswordChangeController extends Notifier<PasswordChangeState> {
  @override
  PasswordChangeState build() => const PasswordChangeState();

  /// Envía el cambio.
  ///
  /// - Cambio obligatorio (sesión abierta con clave temporal): [actual] es
  ///   `null`; el contrato no la exige.
  /// - Cambio voluntario: [actual] es obligatoria.
  ///
  /// Devuelve el resultado si el servidor aceptó el cambio, o `null` si no se
  /// realizó (validación, error o solicitud duplicada).
  Future<PasswordChangeOutcome?> submit({
    String? actual,
    required String nueva,
    required String confirmar,
  }) async {
    if (state.isLoading) {
      return null;
    }

    final requiresCurrent = actual != null;

    final validationError =
        (requiresCurrent ? AuthValidators.claveActual(actual) : null) ??
        AuthValidators.claveNueva(nueva, actual: actual) ??
        AuthValidators.confirmarClave(confirmar, nueva);

    if (validationError != null) {
      _failure(validationError, code: 'VALIDATION_ERROR');
      return null;
    }

    final authState = ref.read(authControllerProvider);
    final session = authState.session;

    if (authState.isLoading || session == null || !session.isValid) {
      _failure(
        'Tu sesión no está activa. Inicia sesión nuevamente.',
        code: 'SESSION_REQUIRED',
      );
      return null;
    }

    state = const PasswordChangeState(status: PasswordChangeStatus.loading);

    final auth = ref.read(authControllerProvider.notifier);

    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(token: session.token, nueva: nueva, actual: actual);
    } on ApiException catch (error) {
      if (!ref.mounted) return null;

      if (error.statusCode == 401) {
        // El 401 puede deberse a la sesión o a la contraseña actual.
        final active = await auth.verifySessionAfterPasswordRejection(
          token: session.token,
        );

        if (!ref.mounted) return null;

        if (!active) {
          // La sesión se invalidó: el aviso global y el guard se encargan.
          state = const PasswordChangeState();
          return null;
        }

        _failure(
          requiresCurrent &&
                  error.message == ApiErrorHandler.unauthorizedMessage
              ? 'La contraseña actual no es correcta.'
              : error.message,
          code: error.code,
        );
        return null;
      }

      _failure(error.message, code: error.code, retryAfter: error.retryAfter);
      return null;
    } catch (_) {
      if (!ref.mounted) return null;

      _failure('Ocurrió un error inesperado.', code: 'UNEXPECTED_ERROR');
      return null;
    }

    final outcome = await auth.applyPasswordChange(token: session.token);

    if (ref.mounted) {
      state = const PasswordChangeState(status: PasswordChangeStatus.success);
    }

    return outcome;
  }

  void _failure(String message, {String? code, int? retryAfter}) {
    state = PasswordChangeState(
      status: PasswordChangeStatus.failure,
      message: message,
      errorCode: code,
      retryAfter: retryAfter,
    );
  }
}
