import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_validators.dart';
import '../../application/password_change_controller.dart';
import '../auth_feedback.dart';

/// Formulario común del cambio de contraseña obligatorio y voluntario.
///
/// Los errores del servidor se muestran con un aviso; los de validación,
/// bajo cada campo. Las contraseñas solo existen en los controladores de
/// texto, que se liberan al cerrar la pantalla.
class PasswordChangeForm extends ConsumerStatefulWidget {
  /// `true` en el cambio voluntario: pide la contraseña actual.
  final bool requireCurrent;

  final String submitLabel;

  /// Se llama cuando el servidor aceptó el cambio, si la pantalla sigue
  /// montada. El aviso de éxito ya lo muestra el formulario.
  final void Function(PasswordChangeOutcome outcome)? onChanged;

  /// Acciones secundarias bajo el botón principal (cancelar, cerrar sesión).
  /// Reciben `true` mientras se envía el formulario.
  final Widget Function(bool cargando)? footerBuilder;

  const PasswordChangeForm({
    super.key,
    required this.requireCurrent,
    required this.submitLabel,
    this.onChanged,
    this.footerBuilder,
  });

  @override
  ConsumerState<PasswordChangeForm> createState() => _PasswordChangeFormState();
}

class _PasswordChangeFormState extends ConsumerState<PasswordChangeForm> {
  final _formKey = GlobalKey<FormState>();
  final _actualCtrl = TextEditingController();
  final _nuevaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (ref.read(passwordChangeControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    // Mensajero raíz capturado antes de esperar: en el cambio obligatorio el
    // guard retira esta pantalla en cuanto la sesión deja de exigir el
    // cambio, y el aviso debe seguir visible en el inicio.
    final messenger = ScaffoldMessenger.of(context);

    final outcome = await ref
        .read(passwordChangeControllerProvider.notifier)
        .submit(
          actual: widget.requireCurrent ? _actualCtrl.text : null,
          nueva: _nuevaCtrl.text,
          confirmar: _confirmarCtrl.text,
        );

    if (outcome == null) return;

    // Si el servidor cerró la sesión, el aviso lo muestra el listener global.
    if (outcome == PasswordChangeOutcome.sessionKept) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Contraseña actualizada correctamente.'),
          ),
        );
    }

    if (!mounted) return;

    _actualCtrl.clear();
    _nuevaCtrl.clear();
    _confirmarCtrl.clear();

    widget.onChanged?.call(outcome);
  }

  void _mostrarError(PasswordChangeState? previous, PasswordChangeState next) {
    final message = next.message;

    if (!next.hasError || message == null) return;

    if (previous != null &&
        previous.hasError &&
        previous.message == next.message) {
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
    ref.listen<PasswordChangeState>(
      passwordChangeControllerProvider,
      _mostrarError,
    );

    final cargando = ref.watch(
      passwordChangeControllerProvider.select((state) => state.isLoading),
    );

    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.requireCurrent) ...[
              AppTextField(
                controller: _actualCtrl,
                label: 'Contraseña actual',
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.password],
                validator: AuthValidators.claveActual,
                enabled: !cargando,
              ),
              const SizedBox(height: 14),
            ],
            AppTextField(
              controller: _nuevaCtrl,
              label: 'Nueva contraseña',
              obscureText: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: (value) => AuthValidators.claveNueva(
                value,
                actual: widget.requireCurrent ? _actualCtrl.text : null,
              ),
              enabled: !cargando,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirmarCtrl,
              label: 'Confirmar nueva contraseña',
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              validator: (value) =>
                  AuthValidators.confirmarClave(value, _nuevaCtrl.text),
              onFieldSubmitted: (_) => _guardar(),
              enabled: !cargando,
            ),
            const SizedBox(height: 8),
            Text(
              'Mínimo 6 caracteres.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              texto: widget.submitLabel,
              cargando: cargando,
              onPressed: _guardar,
            ),
            if (widget.footerBuilder != null) ...[
              const SizedBox(height: 8),
              widget.footerBuilder!(cargando),
            ],
          ],
        ),
      ),
    );
  }
}
