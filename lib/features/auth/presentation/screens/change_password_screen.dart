import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../application/auth_controller.dart';
import '../../application/auth_route_guard.dart';
import '../widgets/auth_form_layout.dart';
import '../widgets/password_change_form.dart';

/// Cambio voluntario de contraseña para usuarios autenticados.
///
/// Ruta protegida (`AuthRoutes.accountPassword`). Por ahora se abre desde la
/// pestaña Perfil provisional de `MainShell`; PER-001 (Charleny) decidirá su
/// acceso definitivo.
class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({super.key});

  void _volver(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AuthRoutes.home);
    }
  }

  void _onChanged(BuildContext context, PasswordChangeOutcome outcome) {
    // Si el servidor cerró la sesión, el aviso global y el guard llevan al
    // login.
    if (outcome != PasswordChangeOutcome.sessionKept) return;

    _volver(context);
  }

  @override
  Widget build(BuildContext context) {
    return AuthFormLayout(
      titulo: 'Cambiar contraseña',
      subtitulo: 'Actualiza la contraseña con la que entras a tu cuenta.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cambiar contraseña',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          PasswordChangeForm(
            requireCurrent: true,
            submitLabel: 'Guardar contraseña',
            onChanged: (outcome) => _onChanged(context, outcome),
            footerBuilder: (cargando) => Center(
              child: TextButton(
                onPressed: cargando ? null : () => _volver(context),
                child: const Text('Cancelar'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
