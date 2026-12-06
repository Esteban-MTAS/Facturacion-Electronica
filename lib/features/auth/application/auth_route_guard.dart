import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';
import 'auth_state.dart';

/// Rutas por defecto del flujo de autenticación.
///
/// Son valores de referencia: durante la integración con UI-001 pueden
/// sustituirse por las rutas reales al construir [AuthRouteGuard].
abstract final class AuthRoutes {
  static const splash = '/inicio';
  static const login = '/login';
  static const register = '/registro';
  static const changePassword = '/cambiar-clave';
  static const home = '/';
}

/// Decide la redirección de navegación según el estado de la sesión.
///
/// Es lógica pura (sin dependencias de GoRouter) para poder probarla y
/// conectarla en `GoRouter.redirect`:
///
/// ```dart
/// redirect: (context, state) => guard.redirect(
///   authState: ref.read(authControllerProvider),
///   restoring: ref.read(authRestoringProvider),
///   location: state.uri.toString(),
/// ),
/// ```
class AuthRouteGuard {
  final String splash;
  final String login;
  final String changePassword;
  final String home;

  /// Rutas accesibles sin sesión (login, registro, recuperación...).
  final Set<String> publicRoutes;

  const AuthRouteGuard({
    this.splash = AuthRoutes.splash,
    this.login = AuthRoutes.login,
    this.changePassword = AuthRoutes.changePassword,
    this.home = AuthRoutes.home,
    this.publicRoutes = const {AuthRoutes.login, AuthRoutes.register},
  });

  /// Devuelve la ruta a la que se debe redirigir, o `null` para permanecer.
  String? redirect({
    required AuthState authState,
    required bool restoring,
    required String location,
  }) {
    final path = Uri.parse(location).path;

    // 1. Mientras se restaura la sesión al arrancar, solo la pantalla de
    //    carga es visible.
    if (restoring) {
      return path == splash ? null : splash;
    }

    // 2. Una sesión que exige cambiar la contraseña no da acceso a ninguna
    //    otra pantalla.
    if (authState.requiresPasswordChange &&
        (authState.session?.isValid ?? false)) {
      return path == changePassword ? null : changePassword;
    }

    // 3. Sesión activa: las pantallas públicas y de carga llevan al inicio.
    if (authState.isAuthenticated) {
      if (path == splash ||
          path == changePassword ||
          publicRoutes.contains(path)) {
        return home;
      }

      return null;
    }

    // 4. Sin sesión válida (incluye expiración y HTTP 401): solo rutas
    //    públicas.
    if (publicRoutes.contains(path)) {
      return null;
    }

    return login;
  }
}

/// Restaura la sesión una única vez al arrancar la aplicación.
///
/// Para reintentar (por ejemplo, tras un error de red), usar
/// `ref.invalidate(authBootstrapProvider)`.
final authBootstrapProvider = FutureProvider<void>((ref) async {
  // Riverpod no permite modificar otros providers durante la construcción:
  // se cede el control antes de que la restauración cambie el estado.
  await Future<void>.value();

  if (!ref.mounted) return;

  await ref.read(authControllerProvider.notifier).restoreSession();
});

/// `true` mientras la restauración inicial está en curso.
final authRestoringProvider = Provider<bool>((ref) {
  return ref.watch(authBootstrapProvider).isLoading;
});

/// Notifica a GoRouter (`refreshListenable`) cada vez que cambia la sesión.
class AuthRouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final authRouterRefreshProvider = Provider<AuthRouterRefresh>((ref) {
  final notifier = AuthRouterRefresh();

  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    if (previous?.status != next.status || previous?.session != next.session) {
      notifier.refresh();
    }
  });

  ref.listen<bool>(authRestoringProvider, (_, _) => notifier.refresh());

  ref.onDispose(notifier.dispose);

  return notifier;
});
