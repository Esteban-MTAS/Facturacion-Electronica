import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import 'auth_controller.dart';
import 'auth_providers.dart';
import 'auth_validators.dart';

enum PasswordRecoveryStatus { idle, loading, success, failure }

/// Estado del formulario de recuperación de contraseña.
///
/// La clave temporal solo vive aquí, en memoria: el provider se libera al
/// salir de la pantalla y nunca se escribe en almacenamiento persistente.
class PasswordRecoveryState {
  final PasswordRecoveryStatus status;
  final String? correo;
  final String? claveTemporal;
  final String? mensaje;
  final String? errorCode;
  final int? retryAfter;

  const PasswordRecoveryState({
    this.status = PasswordRecoveryStatus.idle,
    this.correo,
    this.claveTemporal,
    this.mensaje,
    this.errorCode,
    this.retryAfter,
  });

  bool get isLoading => status == PasswordRecoveryStatus.loading;

  bool get isSuccess =>
      status == PasswordRecoveryStatus.success && claveTemporal != null;

  bool get hasError => status == PasswordRecoveryStatus.failure;

  @override
  String toString() => 'PasswordRecoveryState(status: $status)';
}

final passwordRecoveryControllerProvider =
    NotifierProvider.autoDispose<
      PasswordRecoveryController,
      PasswordRecoveryState
    >(PasswordRecoveryController.new);

/// Recuperación de contraseña (`POST /auth/reset`).
class PasswordRecoveryController extends Notifier<PasswordRecoveryState> {
  @override
  PasswordRecoveryState build() => const PasswordRecoveryState();

  /// Solicita una clave temporal para [correo].
  ///
  /// Ignora las solicitudes mientras hay una en curso o cuando ya se generó
  /// una clave: cada solicitud genera una clave nueva, así que una repetición
  /// accidental invalidaría la que el usuario está viendo.
  Future<void> request({required String correo}) async {
    if (state.isLoading || state.isSuccess) {
      return;
    }

    final validationError = AuthValidators.correo(correo);

    if (validationError != null) {
      state = PasswordRecoveryState(
        status: PasswordRecoveryStatus.failure,
        mensaje: validationError,
        errorCode: 'VALIDATION_ERROR',
      );
      return;
    }

    final email = correo.trim();

    state = PasswordRecoveryState(
      status: PasswordRecoveryStatus.loading,
      correo: email,
    );

    try {
      final result = await ref
          .read(authRepositoryProvider)
          .resetPassword(correo: email);

      if (!ref.mounted) return;

      state = PasswordRecoveryState(
        status: PasswordRecoveryStatus.success,
        correo: email,
        claveTemporal: result.claveTemporal,
        mensaje: result.mensaje,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;

      state = PasswordRecoveryState(
        status: PasswordRecoveryStatus.failure,
        correo: email,
        mensaje: error.message,
        errorCode: error.code,
        retryAfter: error.retryAfter,
      );
    } catch (_) {
      if (!ref.mounted) return;

      state = PasswordRecoveryState(
        status: PasswordRecoveryStatus.failure,
        correo: email,
        mensaje: 'Ocurrió un error inesperado.',
        errorCode: 'UNEXPECTED_ERROR',
      );
    }
  }

  /// Descarta la clave mostrada para poder solicitar otra.
  void startOver() {
    if (state.isLoading) return;

    state = const PasswordRecoveryState();
  }

  /// Inicia sesión con la clave temporal sin que el usuario tenga que
  /// copiarla. `AuthRouteGuard` lleva después al cambio obligatorio.
  Future<void> loginWithTemporaryPassword() async {
    final correo = state.correo;
    final clave = state.claveTemporal;

    if (!state.isSuccess || correo == null || clave == null) {
      return;
    }

    await ref
        .read(authControllerProvider.notifier)
        .login(correo: correo, clave: clave);
  }
}
