import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/clientes_controller.dart';
import '../../domain/entities/cliente.dart';

class ClienteFormScreen extends ConsumerStatefulWidget {
  final Cliente? cliente;
  const ClienteFormScreen({super.key, this.cliente});

  @override
  ConsumerState<ClienteFormScreen> createState() => _ClienteFormScreenState();
}

class _ClienteFormScreenState extends ConsumerState<ClienteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nombreCtrl = TextEditingController(
    text: widget.cliente?.nombre ?? '',
  );
  late final _rncCtrl = TextEditingController(
    text: widget.cliente?.rncCedula ?? '',
  );
  late final _correoCtrl = TextEditingController(
    text: widget.cliente?.correo ?? '',
  );
  late final _telefonoCtrl = TextEditingController(
    text: widget.cliente?.telefono ?? '',
  );
  late final _direccionCtrl = TextEditingController(
    text: widget.cliente?.direccion ?? '',
  );
  bool _guardando = false;

  bool get _esEdicion => widget.cliente != null;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _rncCtrl.dispose();
    _correoCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _guardando = true);

    try {
      final controller = ref.read(clientesControllerProvider.notifier);
      if (_esEdicion) {
        await controller.actualizar(
          id: widget.cliente!.id,
          nombre: _nombreCtrl.text,
          rncCedula: _rncCtrl.text,
          correo: _correoCtrl.text.isEmpty ? null : _correoCtrl.text,
          telefono: _telefonoCtrl.text.isEmpty ? null : _telefonoCtrl.text,
          direccion: _direccionCtrl.text.isEmpty ? null : _direccionCtrl.text,
        );
      } else {
        await controller.crear(
          nombre: _nombreCtrl.text,
          rncCedula: _rncCtrl.text,
          correo: _correoCtrl.text.isEmpty ? null : _correoCtrl.text,
          telefono: _telefonoCtrl.text.isEmpty ? null : _telefonoCtrl.text,
          direccion: _direccionCtrl.text.isEmpty ? null : _direccionCtrl.text,
        );
      }

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _esEdicion ? 'Cliente actualizado.' : 'Cliente creado.',
          ),
        ),
      );
      context.pop();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_esEdicion ? 'Editar cliente' : 'Nuevo cliente'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _nombreCtrl,
                label: 'Nombre completo',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El nombre es obligatorio.'
                    : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _rncCtrl,
                label: 'RNC / Cédula',
                keyboardType: TextInputType.number,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El RNC o cédula es obligatorio.'
                    : null,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _correoCtrl,
                label: 'Correo (opcional)',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _telefonoCtrl,
                label: 'Teléfono (opcional)',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _direccionCtrl,
                label: 'Dirección (opcional)',
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                texto: _esEdicion ? 'Guardar cambios' : 'Crear cliente',
                cargando: _guardando,
                onPressed: _guardar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
