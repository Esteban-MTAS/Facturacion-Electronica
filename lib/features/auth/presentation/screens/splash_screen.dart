import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_theme.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_route_guard.dart';
import '../auth_feedback.dart';
import '../widgets/logout_confirmation.dart';

/// Pantalla de arranque.
///
/// Se muestra mientras se restaura la sesión guardada. Si la verificación
/// falla por un error temporal (sin conexión, HTTP 429, 5xx), permite
/// reintentar o cerrar la sesión guardada.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authControllerProvider);
    final restoring = ref.watch(authRestoringProvider);
    final showRetry = !restoring && !state.isLoading && state.canRetryRestore;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _BrandMark(),
                      const SizedBox(height: 20),
                      const Text(
                        'Facturación Electrónica',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 36),
                      if (showRetry)
                        _RetryPanel(
                          message: _retryMessage(
                            state.message,
                            state.retryAfter,
                          ),
                        )
                      else
                        const _Loading(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _retryMessage(String? message, int? retryAfter) {
    final base = message ?? 'No fue posible verificar tu sesión.';

    if (retryAfter != null && retryAfter > 0) {
      return '$base Podrás reintentar en ${retryAfterText(retryAfter)}.';
    }

    return base;
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    // Cuadro translúcido sobre el degradado, como los botones en relieve.
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
      ),
      child: const Icon(
        Icons.receipt_long_rounded,
        color: Colors.white,
        size: 38,
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Verificando tu sesión',
      child: Column(
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Verificando tu sesión…',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _RetryPanel extends ConsumerWidget {
  final String message;

  const _RetryPanel({required this.message});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    if (!await confirmLogout(context)) return;

    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.cloud_off_rounded,
          size: 40,
          color: Colors.white.withValues(alpha: 0.85),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tu sesión sigue guardada en este dispositivo.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => ref.invalidate(authBootstrapProvider),
          child: const Text('Reintentar'),
        ),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: () => _logout(context, ref),
          child: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
