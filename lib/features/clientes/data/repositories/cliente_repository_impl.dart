import 'package:dio/dio.dart';

import '../../../../core/errors/api_error_handler.dart';
import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/cliente.dart';
import '../../domain/entities/contribuyente.dart';
import '../../domain/repositories/cliente_repository.dart';
import '../datasources/cliente_remote_data_source.dart';
import '../models/cliente_request.dart';

class ClienteRepositoryImpl implements ClienteRepository {
  final ClienteRemoteDataSource _remoteDataSource;
  ClienteRepositoryImpl(this._remoteDataSource);

  @override
  Future<List<Cliente>> obtenerClientes({String? busqueda}) async {
    try {
      return await _remoteDataSource.fetchClientes(busqueda: busqueda);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<Cliente> crearCliente({
    required String nombre,
    required String rncCedula,
    String? correo,
    String? telefono,
    String? direccion,
  }) async {
    try {
      return await _remoteDataSource.createCliente(
        ClienteRequest(
          nombre: nombre,
          rncCedula: rncCedula,
          correo: correo,
          telefono: telefono,
          direccion: direccion,
        ),
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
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
    try {
      return await _remoteDataSource.updateCliente(
        id,
        ClienteRequest(
          nombre: nombre,
          rncCedula: rncCedula,
          correo: correo,
          telefono: telefono,
          direccion: direccion,
        ),
      );
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> eliminarCliente(String id) async {
    try {
      await _remoteDataSource.deleteCliente(id);
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<Contribuyente> consultarRnc(String rnc) async {
    try {
      return await _remoteDataSource.fetchContribuyente(rnc.trim());
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  ApiException _mapError(DioException error) {
    final failure = error.error;
    if (failure is ApiException) return failure;
    return ApiErrorHandler.handle(error);
  }
}
