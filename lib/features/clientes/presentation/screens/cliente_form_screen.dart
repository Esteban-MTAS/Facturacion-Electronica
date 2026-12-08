import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../application/cliente_providers.dart';
import '../../application/clientes_controller.dart';
import '../../domain/entities/cliente.dart';

/// El RNC es opcional; si se escribe debe tener 9 (RNC) u 11 (cédula)
/// dígitos, como pide el contrato de la API.
String? validarRnc(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return null;
  if (!RegExp(r'^\d{9}(\d{2})?$').hasMatch(texto)) {
    return 'Debe tener 9 dígitos (RNC) u 11 (cédula), solo números.';
  }
  return null;
}

String? validarCorreo(String? valor) {
  final texto = valor?.trim() ?? '';
  if (texto.isEmpty) return null;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(texto)) {
    return 'Escribe un correo válido, por ejemplo nombre@dominio.com.';
  }
  return null;
}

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
  bool _consultando = false;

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

  void _avisar(String mensaje, {SnackBarAction? accion}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje), action: accion));
  }

  /// Consulta el RNC en la DGII. Si el nombre está vacío lo completa; si ya
  /// hay uno distinto, ofrece usar el de la DGII sin sobrescribir.
  Future<void> _consultarRnc() async {
    final texto = _rncCtrl.text.trim();
    final error = texto.isEmpty
        ? 'Escribe el RNC o la cédula para consultarlo.'
        : validarRnc(texto);
    if (error != null) {
      _avisar(error);
      return;
    }

    setState(() => _consultando = true);
    try {
      final c = await ref.read(clienteRepositoryProvider).consultarRnc(texto);
      if (!mounted) return;

      final inactivo = c.estado != null && c.estado!.toUpperCase() != 'ACTIVO';
      final aviso = inactivo ? ' Estado en la DGII: ${c.estado}.' : '';

      if (_nombreCtrl.text.trim().isEmpty) {
        _nombreCtrl.text = c.nombre;
        _avisar('Datos completados desde la DGII.$aviso');
      } else if (_nombreCtrl.text.trim() != c.nombre) {
        _avisar(
          'La DGII lo registra como "${c.nombre}".$aviso',
          accion: SnackBarAction(
            label: 'Usar nombre',
            onPressed: () => _nombreCtrl.text = c.nombre,
          ),
        );
      } else {
        _avisar('El nombre coincide con la DGII.$aviso');
      }
    } on ApiException catch (e) {
      _avisar(
        e.statusCode == 404
            ? 'No se encontró ese RNC en la DGII. Revisa el número.'
            : e.message,
      );
    } finally {
      if (mounted) setState(() => _consultando = false);
    }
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
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _nombreCtrl,
                label: 'Nombre completo',
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Escribe el nombre o la razón social.'
                    : null,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _rncCtrl,
                label: 'RNC o cédula (opcional)',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                validator: validarRnc,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: (_consultando || _guardando)
                      ? null
                      : _consultarRnc,
                  icon: _consultando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.travel_explore_rounded),
                  label: const Text('Consultar en la DGII'),
                ),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _correoCtrl,
                label: 'Correo (opcional)',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: validarCorreo,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _telefonoCtrl,
                label: 'Teléfono (opcional)',
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _direccionCtrl,
                label: 'Dirección (opcional)',
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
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
