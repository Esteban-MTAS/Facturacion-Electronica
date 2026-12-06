import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_theme.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../widgets/auth_form_layout.dart';
import '../widgets/logout_confirmation.dart';

/// Bloqueo por cambio obligatorio de contraseña (`debe_cambiar_clave`).
///
/// `AuthRouteGuard` impide salir de esta pantalla mientras la sesión exija el
/// cambio. El formulario de cambio pertenece a AUTH-003; por ahora solo se
/// informa al usuario y se permite cerrar la sesión.
class PasswordChangeRequiredScreen extends ConsumerWidget {
  const PasswordChangeRequiredScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    if (!await confirmLogout(context)) return;

    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cargando = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );
    final correo = ref.watch(
      authControllerProvider.select((state) => state.user?.correo),
    );

    final textTheme = Theme.of(context).textTheme;

    return AuthFormLayout(
      titulo: 'Cambia tu contraseña',
      subtitulo:
          'Por seguridad, debes establecer una nueva contraseña antes de '
          'continuar.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.lock_reset_rounded,
            size: 48,
            color: AppColors.green,
          ),
          const SizedBox(height: 16),
          Text(
            'Cambio de contraseña obligatorio',
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            correo == null
                ? 'Tu cuenta requiere una nueva contraseña.'
                : 'La cuenta $correo requiere una nueva contraseña.',
            textAlign: TextAlign.center,
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'El cambio de contraseña estará disponible en una próxima '
            'versión de la aplicación. Mientras tanto, no es posible '
            'acceder al resto de las funciones.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            texto: 'Cerrar sesión',
            cargando: cargando,
            onPressed: () => _logout(context, ref),
          ),
        ],
      ),
    );
  }
}
