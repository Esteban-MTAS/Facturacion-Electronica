import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/cliente.dart';
import 'cliente_providers.dart';

final clientesControllerProvider =
    AsyncNotifierProvider<ClientesController, List<Cliente>>(
      ClientesController.new,
    );

class ClientesController extends AsyncNotifier<List<Cliente>> {
  @override
  Future<List<Cliente>> build() {
    return ref.read(clienteRepositoryProvider).obtenerClientes();
  }

  Future<void> refrescar() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(clienteRepositoryProvider).obtenerClientes(),
    );
  }

  Future<void> crear({
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  }) async {
    final nuevo = await ref
        .read(clienteRepositoryProvider)
        .crearCliente(
          nombre: nombre,
          rncCedula: rncCedula,
          correo: correo,
          telefono: telefono,
          direccion: direccion,
        );
    state = AsyncValue.data([...(state.value ?? []), nuevo]);
  }

  Future<void> actualizar({
    required String id,
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  }) async {
    final actualizado = await ref
        .read(clienteRepositoryProvider)
        .actualizarCliente(
          id: id,
          nombre: nombre,
          rncCedula: rncCedula,
          correo: correo,
          telefono: telefono,
          direccion: direccion,
        );
    state = AsyncValue.data([
      for (final c in state.value ?? const <Cliente>[])
        if (c.id == actualizado.id) actualizado else c,
    ]);
  }

  Future<void> eliminar(String id) async {
    await ref.read(clienteRepositoryProvider).eliminarCliente(id);
    state = AsyncValue.data([
      for (final c in state.value ?? const <Cliente>[])
        if (c.id != id) c,
    ]);
  }
}
