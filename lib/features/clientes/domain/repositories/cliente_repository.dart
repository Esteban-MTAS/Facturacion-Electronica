import '../entities/cliente.dart';

abstract interface class ClienteRepository {
  Future<List<Cliente>> obtenerClientes();

  Future<Cliente> crearCliente({
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  });

  Future<Cliente> actualizarCliente({
    required String id,
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  });

  Future<void> eliminarCliente(String id);
}
