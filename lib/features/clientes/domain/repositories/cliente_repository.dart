import '../entities/cliente.dart';
import '../entities/contribuyente.dart';

abstract interface class ClienteRepository {
  Future<List<Cliente>> obtenerClientes({String? busqueda});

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

  /// Consulta en línea un RNC o cédula en la DGII.
  Future<Contribuyente> consultarRnc(String rnc);
}
