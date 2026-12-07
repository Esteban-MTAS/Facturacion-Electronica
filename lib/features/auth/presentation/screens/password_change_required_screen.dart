import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/auth_controller.dart';
import '../widgets/auth_form_layout.dart';
import '../widgets/logout_confirmation.dart';
import '../widgets/password_change_form.dart';

/// Cambio obligatorio de contraseña (`debe_cambiar_clave`).
///
/// `AuthRouteGuard` impide salir de esta pantalla mientras la sesión exija el
/// cambio. La sesión se abrió con una clave temporal, así que el contrato no
/// exige la contraseña actual. Tras un cambio correcto, el guard lleva al
/// inicio; si el servidor cerró la sesión, al login.
class PasswordChangeRequiredScreen extends ConsumerWidget {
  const PasswordChangeRequiredScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    if (!await confirmLogout(context)) return;

    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final correo = ref.watch(
      authControllerProvider.select((state) => state.user?.correo),
    );
    final cerrando = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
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
          Text('Nueva contraseña', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            correo == null
                ? 'Iniciaste sesión con una clave temporal. Crea una '
                      'contraseña nueva para continuar.'
                : 'Iniciaste sesión en $correo con una clave temporal. Crea '
                      'una contraseña nueva para continuar.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          PasswordChangeForm(
            requireCurrent: false,
            submitLabel: 'Guardar contraseña',
            footerBuilder: (cargando) => Center(
              child: TextButton(
                onPressed: cargando || cerrando
                    ? null
                    : () => _logout(context, ref),
                child: const Text('Cerrar sesión'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
