import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/clientes_controller.dart';
import '../../domain/entities/cliente.dart';
import '../cliente_routes.dart';

/// Lista de clientes con búsqueda en el servidor (CLI-001).
class ClientesListScreen extends ConsumerStatefulWidget {
  const ClientesListScreen({super.key});

  @override
  ConsumerState<ClientesListScreen> createState() => _ClientesListScreenState();
}

class _ClientesListScreenState extends ConsumerState<ClientesListScreen> {
  /// Espera tras la última tecla para no superar el límite de llamadas.
  static const _espera = Duration(milliseconds: 500);

  final _busquedaCtrl = TextEditingController();
  Timer? _temporizador;

  @override
  void dispose() {
    _temporizador?.cancel();
    _busquedaCtrl.dispose();
    super.dispose();
  }

  void _alEscribir(String texto) {
    _temporizador?.cancel();
    setState(() {});
    _temporizador = Timer(_espera, () => _ejecutar(() => _buscar(texto)));
  }

  Future<void> _buscar(String texto) =>
      ref.read(clientesControllerProvider.notifier).buscar(texto);

  Future<void> _ejecutar(Future<void> Function() accion) async {
    try {
      await accion();
    } on ApiException catch (e) {
      _avisar(e.message);
    }
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  void _limpiar() {
    _busquedaCtrl.clear();
    _temporizador?.cancel();
    setState(() {});
    _ejecutar(() => _buscar(''));
  }

  @override
  Widget build(BuildContext context) {
    final clientesAsync = ref.watch(clientesControllerProvider);
    final texto = Theme.of(context).textTheme;
    final cantidad = clientesAsync.value?.length;
    final buscando = _busquedaCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(ClienteRoutes.nuevo),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Nuevo cliente'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('Clientes', style: texto.headlineSmall),
                const SizedBox(width: 10),
                if (cantidad != null)
                  Flexible(
                    child: Text(
                      buscando
                          ? '$cantidad resultados'
                          : (cantidad == 1
                                ? '1 cliente'
                                : '$cantidad clientes'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: texto.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _busquedaCtrl,
              onChanged: _alEscribir,
              textInputAction: TextInputAction.search,
              onSubmitted: (t) {
                _temporizador?.cancel();
                _ejecutar(() => _buscar(t));
              },
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, RNC o correo',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _busquedaCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _limpiar,
                      ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: clientesAsync.when(
              loading: () => const LoadingView(mensaje: 'Cargando clientes...'),
              error: (error, stackTrace) => ErrorView(
                mensaje: error is ApiException
                    ? error.message
                    : 'No se pudieron cargar los clientes.',
                onReintentar: () => _ejecutar(
                  () =>
                      ref.read(clientesControllerProvider.notifier).refrescar(),
                ),
              ),
              data: (clientes) {
                if (clientes.isEmpty) {
                  return buscando
                      ? const EmptyStateView(
                          icono: Icons.search_off_rounded,
                          mensaje: 'No hay clientes con ese dato. Prueba con otro nombre o RNC.',
                        )
                      : EmptyStateView(
                          icono: Icons.people_outline,
                          mensaje: 'Aún no tienes clientes. Agrega uno para poder facturarle.',
                          textoAccion: 'Agregar cliente',
                          onAccion: () => context.push(ClienteRoutes.nuevo),
                        );
                }

                return RefreshIndicator(
                  onRefresh: () => _ejecutar(
                    () => ref
                        .read(clientesControllerProvider.notifier)
                        .refrescar(),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: clientes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _ClienteTile(
                      cliente: clientes[index],
                      onEliminar: () => _confirmarEliminar(clientes[index]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarEliminar(Cliente cliente) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          '¿Eliminar a "${cliente.nombre}"? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    await _ejecutar(() async {
      await ref.read(clientesControllerProvider.notifier).eliminar(cliente.id);
      _avisar('Cliente eliminado.');
    });
  }
}

class _ClienteTile extends StatelessWidget {
  final Cliente cliente;
  final VoidCallback onEliminar;

  const _ClienteTile({required this.cliente, required this.onEliminar});

  String get _iniciales {
    final partes = cliente.nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return (partes.first[0] + partes[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final detalle = [
      cliente.rncCedula.isEmpty ? 'Sin RNC' : 'RNC ${cliente.rncCedula}',
      if (cliente.telefono != null) cliente.telefono!,
    ].join('  ·  ');

    return Material(
      color: tema.colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () =>
            context.push(ClienteRoutes.editar(cliente.id), extra: cliente),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: tema.colorScheme.primary.withValues(
                  alpha: 0.1,
                ),
                foregroundColor: tema.colorScheme.primary,
                child: Text(
                  _iniciales,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Eliminar a ${cliente.nombre}',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: onEliminar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
