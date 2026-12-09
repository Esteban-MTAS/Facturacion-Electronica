import 'package:facturacion_electronica/core/errors/api_exception.dart';
import 'package:facturacion_electronica/features/clientes/domain/entities/cliente.dart';
import 'package:facturacion_electronica/features/clientes/domain/entities/contribuyente.dart';
import 'package:facturacion_electronica/features/clientes/domain/repositories/cliente_repository.dart';

/// Repositorio en memoria: ninguna prueba llama a la API real.
class FakeClienteRepository implements ClienteRepository {
  List<Cliente> clientes = [
    const Cliente(
      id: '1',
      nombre: 'EMPRESA EJEMPLO SRL',
      rncCedula: '131880681',
      correo: 'compras@ejemplo.com',
    ),
    const Cliente(id: '2', nombre: 'Ana Pérez', rncCedula: ''),
  ];

  ApiException? failure;
  int fetchCalls = 0;
  String? ultimaBusqueda;
  int _nextId = 100;

  void _check() {
    final error = failure;
    if (error != null) throw error;
  }

  @override
  Future<List<Cliente>> obtenerClientes({String? busqueda}) async {
    fetchCalls++;
    ultimaBusqueda = busqueda;
    _check();
    final q = (busqueda ?? '').toLowerCase();
    if (q.isEmpty) return List.of(clientes);
    return clientes
        .where(
          (c) => c.nombre.toLowerCase().contains(q) || c.rncCedula.contains(q),
        )
        .toList();
  }

  @override
  Future<Cliente> crearCliente({
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  }) async {
    _check();
    return Cliente(
      id: '${_nextId++}',
      nombre: nombre,
      rncCedula: rncCedula,
      correo: correo,
      telefono: telefono,
      direccion: direccion,
    );
  }

  @override
  Future<Cliente> actualizarCliente({
    required String id,
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  }) async {
    _check();
    return Cliente(
      id: id,
      nombre: nombre,
      rncCedula: rncCedula,
      correo: correo,
      telefono: telefono,
      direccion: direccion,
    );
  }

  int rncCalls = 0;
  Contribuyente contribuyente = const Contribuyente(
    rnc: '131880681',
    nombre: 'EMPRESA DGII SRL',
    estado: 'ACTIVO',
  );

  @override
  Future<Contribuyente> consultarRnc(String rnc) async {
    rncCalls++;
    _check();
    return contribuyente;
  }

  @override
  Future<void> eliminarCliente(String id) async => _check();
}
