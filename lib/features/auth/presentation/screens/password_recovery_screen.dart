import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_theme.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_route_guard.dart';
import '../../application/auth_validators.dart';
import '../../application/password_recovery_controller.dart';
import '../auth_feedback.dart';
import '../widgets/auth_form_layout.dart';

/// Recuperación de contraseña (`POST /auth/reset`).
///
/// Muestra la clave temporal que devuelve el servidor y permite entrar con
/// ella sin copiarla. Al iniciar sesión, `debe_cambiar_clave` es `true` y el
/// guard lleva al cambio obligatorio.
class PasswordRecoveryScreen extends ConsumerStatefulWidget {
  /// Correo escrito en el login, para no volver a pedirlo.
  final String? initialEmail;

  const PasswordRecoveryScreen({super.key, this.initialEmail});

  @override
  ConsumerState<PasswordRecoveryScreen> createState() =>
      _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState
    extends ConsumerState<PasswordRecoveryScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _correoCtrl = TextEditingController(
    text: widget.initialEmail?.trim() ?? '',
  );

  @override
  void dispose() {
    _correoCtrl.dispose();
    super.dispose();
  }

  void _solicitar() {
    if (ref.read(passwordRecoveryControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    ref
        .read(passwordRecoveryControllerProvider.notifier)
        .request(correo: _correoCtrl.text);
  }

  void _volverAlLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AuthRoutes.login);
    }
  }

  void _mostrarError(
    PasswordRecoveryState? previous,
    PasswordRecoveryState next,
  ) {
    final message = next.mensaje;

    if (!next.hasError || message == null) return;

    if (previous != null &&
        previous.hasError &&
        previous.mensaje == next.mensaje) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(messageWithRetry(message, next.retryAfter))),
      );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PasswordRecoveryState>(
      passwordRecoveryControllerProvider,
      _mostrarError,
    );

    final recovery = ref.watch(passwordRecoveryControllerProvider);

    return AuthFormLayout(
      titulo: 'Recuperar contraseña',
      subtitulo:
          'Te daremos una clave temporal para entrar y crear una contraseña '
          'nueva.',
      child: recovery.isSuccess
          ? _ClaveTemporal(recovery: recovery, onVolver: _volverAlLogin)
          : _buildFormulario(context, recovery.isLoading),
    );
  }

  Widget _buildFormulario(BuildContext context, bool cargando) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Recuperar contraseña',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Escribe el correo de tu cuenta.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          AppTextField(
            controller: _correoCtrl,
            label: 'Correo',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            validator: AuthValidators.correo,
            onFieldSubmitted: (_) => _solicitar(),
            enabled: !cargando,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            texto: 'Obtener clave temporal',
            cargando: cargando,
            onPressed: _solicitar,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: cargando ? null : _volverAlLogin,
              child: const Text('Volver al inicio de sesión'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clave temporal generada. Visible por defecto (criterio de AUTH-003), con
/// opción de ocultarla; no se copia al portapapeles.
class _ClaveTemporal extends ConsumerStatefulWidget {
  final PasswordRecoveryState recovery;
  final VoidCallback onVolver;

  const _ClaveTemporal({required this.recovery, required this.onVolver});

  @override
  ConsumerState<_ClaveTemporal> createState() => _ClaveTemporalState();
}

class _ClaveTemporalState extends ConsumerState<_ClaveTemporal> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final clave = widget.recovery.claveTemporal ?? '';

    final entrando = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.key_rounded, size: 44, color: AppSection.verify.color),
        const SizedBox(height: 12),
        Text(
          widget.recovery.mensaje ?? 'Clave temporal generada.',
          textAlign: TextAlign.center,
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          widget.recovery.correo ?? '',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Text('Tu clave temporal', style: textTheme.labelLarge),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          decoration: BoxDecoration(
            color: AppPalette.of(context).field,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppSection.verify.color, width: 1.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  label: _visible ? 'Clave temporal' : 'Clave temporal oculta',
                  child: Text(
                    _visible ? clave : '•' * clave.length,
                    key: const ValueKey('clave-temporal'),
                    style: textTheme.headlineSmall?.copyWith(
                      fontFamily: 'monospace',
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: _visible ? 'Ocultar clave' : 'Mostrar clave',
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _visible = !_visible),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Es válida durante 1 hora y solo puede usarse una vez. Al entrar '
          'tendrás que crear una contraseña nueva.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          texto: 'Entrar con la clave temporal',
          cargando: entrando,
          onPressed: () => ref
              .read(passwordRecoveryControllerProvider.notifier)
              .loginWithTemporaryPassword(),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: entrando ? null : widget.onVolver,
            child: const Text('Volver al inicio de sesión'),
          ),
        ),
      ],
    );
  }
}
