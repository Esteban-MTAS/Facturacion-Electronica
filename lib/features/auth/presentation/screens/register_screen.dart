import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_route_guard.dart';
import '../../application/auth_state.dart';
import '../../application/auth_validators.dart';
import '../widgets/auth_form_layout.dart';

/// Registro de usuario.
///
/// Los mensajes (éxito y error) los muestra el listener global de
/// `FacturacionApp`; esta pantalla solo regresa al login tras registrar.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _claveCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();

  @override
  void dispose() {
    _correoCtrl.dispose();
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _claveCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  void _registrar() {
    if (ref.read(authControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    ref
        .read(authControllerProvider.notifier)
        .register(
          correo: _correoCtrl.text,
          nombre: _nombreCtrl.text,
          apellido: _apellidoCtrl.text,
          clave: _claveCtrl.text,
          confirmarClave: _confirmarCtrl.text,
        );
  }

  void _volverAlLogin() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AuthRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthStatus>(
      authControllerProvider.select((state) => state.status),
      (previous, next) {
        if (next != AuthStatus.registered) return;

        // Se espera al siguiente frame para que el listener global muestre
        // antes el mensaje de éxito; después se limpia y se vuelve al login.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;

          ref.read(authControllerProvider.notifier).clearFeedback();
          _volverAlLogin();
        });
      },
    );

    final cargando = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );

    return AuthFormLayout(
      titulo: 'Crea tu cuenta',
      subtitulo:
          'Regístrate para emitir tus comprobantes fiscales electrónicos.',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Registro', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 20),
              AppTextField(
                controller: _nombreCtrl,
                label: 'Nombre',
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.givenName],
                validator: AuthValidators.nombre,
                enabled: !cargando,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _apellidoCtrl,
                label: 'Apellido',
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.familyName],
                validator: AuthValidators.apellido,
                enabled: !cargando,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _correoCtrl,
                label: 'Correo',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: AuthValidators.correo,
                enabled: !cargando,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _claveCtrl,
                label: 'Contraseña',
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: AuthValidators.claveRegistro,
                enabled: !cargando,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _confirmarCtrl,
                label: 'Confirmar contraseña',
                obscureText: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) =>
                    AuthValidators.confirmarClave(v, _claveCtrl.text),
                onFieldSubmitted: (_) => _registrar(),
                enabled: !cargando,
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                texto: 'Registrarme',
                cargando: cargando,
                onPressed: _registrar,
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: cargando ? null : _volverAlLogin,
                  child: const Text('¿Ya tienes cuenta? Inicia sesión'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
