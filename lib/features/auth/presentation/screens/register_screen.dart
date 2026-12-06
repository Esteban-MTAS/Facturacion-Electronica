import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/auth_controller.dart';
import '../../application/auth_state.dart';
import '../../application/auth_validators.dart';
import '../widgets/auth_header.dart';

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
    if (!_formKey.currentState!.validate()) return;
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

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (next.status == AuthStatus.registered) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.message ?? 'Cuenta creada.')),
        );
        ref.read(authControllerProvider.notifier).clearFeedback();
        context.pop();
      } else if (next.status == AuthStatus.failure && next.message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next.message!)));
      }
    });

    final state = ref.watch(authControllerProvider);

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthHeader(
              titulo: 'Crea tu cuenta',
              subtitulo: 'Regístrate para emitir tus comprobantes fiscales electrónicos.',
            ),
            Transform.translate(
              offset: const Offset(0, -28),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Registro',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 20),
                        AppTextField(
                          controller: _nombreCtrl,
                          label: 'Nombre',
                          validator: AuthValidators.nombre,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          controller: _apellidoCtrl,
                          label: 'Apellido',
                          validator: AuthValidators.apellido,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          controller: _correoCtrl,
                          label: 'Correo',
                          keyboardType: TextInputType.emailAddress,
                          validator: AuthValidators.correo,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          controller: _claveCtrl,
                          label: 'Contraseña',
                          obscureText: true,
                          validator: AuthValidators.claveRegistro,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          controller: _confirmarCtrl,
                          label: 'Confirmar contraseña',
                          obscureText: true,
                          validator: (v) =>
                              AuthValidators.confirmarClave(v, _claveCtrl.text),
                        ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          texto: 'Registrarme',
                          cargando: state.isLoading,
                          onPressed: _registrar,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
