import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/empty_state_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../application/clientes_controller.dart';
import '../../domain/entities/cliente.dart';

class ClientesListScreen extends ConsumerWidget {
  const ClientesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientesAsync = ref.watch(clientesControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Clientes')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/clientes/nuevo'),
        child: const Icon(Icons.add),
      ),
      body: clientesAsync.when(
        loading: () => const LoadingView(mensaje: 'Cargando clientes...'),
        error: (error, stackTrace) => ErrorView(
          mensaje: error is ApiException
              ? error.message
              : 'No se pudieron cargar los clientes.',
          onReintentar: () =>
              ref.read(clientesControllerProvider.notifier).refrescar(),
        ),
        data: (clientes) {
          if (clientes.isEmpty) {
            return EmptyStateView(
              icono: Icons.people_outline,
              mensaje: 'Aún no tienes clientes registrados.',
              textoAccion: 'Agregar cliente',
              onAccion: () => context.push('/clientes/nuevo'),
            );
          }

          return RefreshIndicator(
            onRefresh: () =>
                ref.read(clientesControllerProvider.notifier).refrescar(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: clientes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final cliente = clientes[index];
                return Card(
                  child: ListTile(
                    title: Text(cliente.nombre),
                    subtitle: Text(cliente.rncCedula),
                    onTap: () => context.push(
                      '/clientes/${cliente.id}/editar',
                      extra: cliente,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          _confirmarEliminar(context, ref, cliente),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmarEliminar(
    BuildContext context,
    WidgetRef ref,
    Cliente cliente,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          '¿Eliminar a "${cliente.nombre}"? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(clientesControllerProvider.notifier).eliminar(cliente.id);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}
