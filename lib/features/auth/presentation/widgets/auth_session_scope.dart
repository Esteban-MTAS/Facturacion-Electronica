import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/auth_controller.dart';
import '../../application/auth_lifecycle_observer.dart';
import '../../application/auth_route_guard.dart';

/// Conecta el ciclo de vida de la sesión con la aplicación.
///
/// - Lanza la restauración automática de la sesión al montarse.
/// - Revisa la expiración cuando la aplicación vuelve del segundo plano.
///
/// Integración pendiente (UI-001): envolver `MaterialApp.router` en
/// `lib/app/app.dart`:
///
/// ```dart
/// return AuthSessionScope(child: MaterialApp.router(...));
/// ```
class AuthSessionScope extends ConsumerStatefulWidget {
  final Widget child;

  const AuthSessionScope({super.key, required this.child});

  @override
  ConsumerState<AuthSessionScope> createState() => _AuthSessionScopeState();
}

class _AuthSessionScopeState extends ConsumerState<AuthSessionScope> {
  late final AuthLifecycleObserver _observer;

  @override
  void initState() {
    super.initState();

    _observer = AuthLifecycleObserver(
      onResumed: () =>
          ref.read(authControllerProvider.notifier).checkSessionExpiration(),
    );

    WidgetsBinding.instance.addObserver(_observer);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_observer);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Mantiene viva y ejecuta una vez la restauración inicial.
    ref.watch(authBootstrapProvider);

    return widget.child;
  }
}
