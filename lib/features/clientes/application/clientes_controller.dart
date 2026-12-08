import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_exception.dart';
import '../domain/entities/cliente.dart';
import 'cliente_providers.dart';

final clientesControllerProvider =
    AsyncNotifierProvider<ClientesController, List<Cliente>>(
      ClientesController.new,
    );

class ClientesController extends AsyncNotifier<List<Cliente>> {
  String _busqueda = '';

  /// Texto de búsqueda vigente (`q` de `GET /clientes`).
  String get busqueda => _busqueda;

  @override
  Future<List<Cliente>> build() {
    return ref
        .read(clienteRepositoryProvider)
        .obtenerClientes(busqueda: _busqueda);
  }

  /// Busca en el servidor por nombre, RNC o correo. Un texto vacío vuelve a
  /// listar todos.
  Future<void> buscar(String texto) async {
    _busqueda = texto.trim();
    await refrescar();
  }

  /// Vuelve a cargar la lista. Si falla y ya había datos, conserva la lista
  /// anterior y relanza el error para que la pantalla lo avise.
  Future<void> refrescar() async {
    final anterior = state;
    // Sin estado de carga: la lista visible no se borra mientras se consulta.
    if (!anterior.hasValue) state = const AsyncLoading<List<Cliente>>();
    try {
      final lista = await ref
          .read(clienteRepositoryProvider)
          .obtenerClientes(busqueda: _busqueda);
      state = AsyncValue.data(lista);
    } on ApiException catch (error, stack) {
      if (anterior.hasValue) {
        state = AsyncValue.data(anterior.requireValue);
        rethrow;
      }
      state = AsyncValue.error(error, stack);
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
    }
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
    state = AsyncValue.data([...(state.value ?? const []), nuevo]);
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
