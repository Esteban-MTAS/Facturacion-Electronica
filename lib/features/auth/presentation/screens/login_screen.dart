import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_route_guard.dart';
import '../../application/auth_validators.dart';
import '../widgets/auth_form_layout.dart';

/// Inicio de sesión.
///
/// La navegación tras autenticar la decide `AuthRouteGuard` y los mensajes
/// los muestra el listener global de `FacturacionApp`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _correoCtrl = TextEditingController();
  final _claveCtrl = TextEditingController();

  @override
  void dispose() {
    _correoCtrl.dispose();
    _claveCtrl.dispose();
    super.dispose();
  }

  void _iniciarSesion() {
    if (ref.read(authControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    ref
        .read(authControllerProvider.notifier)
        .login(correo: _correoCtrl.text, clave: _claveCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final cargando = ref.watch(
      authControllerProvider.select((state) => state.isLoading),
    );

    return AuthFormLayout(
      titulo: 'Bienvenido de nuevo',
      subtitulo: 'Gestiona tus comprobantes fiscales de forma simple y rápida.',
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Iniciar sesión',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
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
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: AuthValidators.claveLogin,
                onFieldSubmitted: (_) => _iniciarSesion(),
                enabled: !cargando,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: cargando
                      ? null
                      : () => context.push(
                          AuthRoutes.recoverPassword,
                          extra: _correoCtrl.text.trim(),
                        ),
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                texto: 'Entrar',
                cargando: cargando,
                onPressed: _iniciarSesion,
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: cargando
                      ? null
                      : () => context.push(AuthRoutes.register),
                  child: const Text('¿No tienes cuenta? Regístrate'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
