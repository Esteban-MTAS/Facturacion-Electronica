import '../application/auth_state.dart';

/// Texto legible para la espera de HTTP 429 (`Retry-After`).
String retryAfterText(int seconds) {
  if (seconds < 60) {
    return '$seconds s';
  }

  final minutes = (seconds / 60).ceil();

  return minutes == 1 ? '1 minuto' : '$minutes minutos';
}

/// Añade al [message] la espera de HTTP 429, si la hay.
String messageWithRetry(String message, int? retryAfter) {
  if (retryAfter != null && retryAfter > 0) {
    return '$message Podrás reintentar en ${retryAfterText(retryAfter)}.';
  }

  return message;
}

/// Mensaje que debe mostrarse al usuario tras un cambio de estado de la
/// sesión, o `null` si no corresponde mostrar nada.
///
/// Se usa desde un único listener global para que cada mensaje aparezca una
/// sola vez, aunque haya varias pantallas montadas en la pila de navegación,
/// y para que los mensajes de expiración (HTTP 401) sigan visibles después
/// de la redirección al login.
String? authFeedbackMessage(AuthState? previous, AuthState next) {
  if (previous != null &&
      previous.status == next.status &&
      previous.message == next.message) {
    return null;
  }

  final message = next.message?.trim();

  if (message == null || message.isEmpty) {
    return null;
  }

  switch (next.status) {
    case AuthStatus.failure:
      // La pantalla de carga muestra este error con la opción de reintentar.
      if (next.canRetryRestore) {
        return null;
      }

      return messageWithRetry(message, next.retryAfter);

    case AuthStatus.registered:
    case AuthStatus.initial:
      return message;

    // El inicio de sesión exitoso se confirma con la navegación y el cambio
    // obligatorio de contraseña tiene su propia pantalla.
    case AuthStatus.loading:
    case AuthStatus.authenticated:
    case AuthStatus.passwordChangeRequired:
      return null;
  }
}
