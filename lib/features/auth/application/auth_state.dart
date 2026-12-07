import '../domain/entities/auth_session.dart';
import '../domain/entities/auth_user.dart';

enum AuthStatus {
  initial,
  loading,
  registered,
  authenticated,
  passwordChangeRequired,
  failure,
}

class AuthState {
  final AuthStatus status;
  final AuthSession? session;
  final AuthUser? registeredUser;
  final String? message;
  final String? errorCode;
  final int? retryAfter;

  /// `true` cuando la restauración inicial falló por un error temporal (sin
  /// conexión, HTTP 429, 5xx...) y la sesión guardada se conservó para
  /// reintentar la verificación.
  final bool canRetryRestore;

  const AuthState({
    this.status = AuthStatus.initial,
    this.session,
    this.registeredUser,
    this.message,
    this.errorCode,
    this.retryAfter,
    this.canRetryRestore = false,
  });

  bool get isLoading => status == AuthStatus.loading;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && (session?.isValid ?? false);

  bool get isRegistered => status == AuthStatus.registered;

  bool get requiresPasswordChange =>
      status == AuthStatus.passwordChangeRequired;

  bool get hasError => status == AuthStatus.failure;

  AuthUser? get user => session?.usuario;
}
