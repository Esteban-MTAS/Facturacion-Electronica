import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/application/auth_state.dart';
import '../features/auth/presentation/auth_feedback.dart';
import '../features/auth/presentation/widgets/auth_session_scope.dart';
import 'app_theme.dart';
import 'routes/app_router.dart';

/// Política de reintentos de Riverpod para toda la app: ninguno.
///
/// Riverpod 3 reintenta por defecto hasta 10 veces un provider que falla.
/// Aquí cada fallo de la API se muestra y el usuario decide si reintenta: así
/// no se repiten llamadas solas ni se acerca el límite de la API (QA-001).
Duration? noAutomaticRetry(int retryCount, Object error) => null;

class FacturacionApp extends ConsumerStatefulWidget {
  const FacturacionApp({super.key});

  @override
  ConsumerState<FacturacionApp> createState() => _FacturacionAppState();
}

class _FacturacionAppState extends ConsumerState<FacturacionApp> {
  // Mensajero raíz: los avisos sobreviven a las redirecciones (por ejemplo,
  // «Tu sesión ha expirado» sigue visible al volver al login).
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  void _showFeedback(AuthState? previous, AuthState next) {
    final message = authFeedbackMessage(previous, next);

    if (message == null) return;

    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    // Único listener de mensajes de sesión: evita avisos duplicados cuando
    // varias pantallas de autenticación están montadas a la vez.
    ref.listen<AuthState>(authControllerProvider, _showFeedback);

    final router = ref.watch(appRouterProvider);

    return AuthSessionScope(
      child: MaterialApp.router(
        title: 'Facturación Electrónica',
        debugShowCheckedModeBanner: false,
        // Sigue el modo del teléfono: claro u oscuro.
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        scaffoldMessengerKey: _messengerKey,
        routerConfig: router,
      ),
    );
  }
}
