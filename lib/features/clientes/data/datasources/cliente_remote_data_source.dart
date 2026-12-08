import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../models/cliente_model.dart';
import '../models/cliente_request.dart';

class ClienteRemoteDataSource {
  final Dio _dio;
  ClienteRemoteDataSource(this._dio);

  Future<List<ClienteModel>> fetchClientes() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.clients,
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = response.data;

    if (response.statusCode != 200 ||
        data is! Map<String, dynamic> ||
        data['ok'] != true) {
      throw _invalidResponse(response.statusCode);
    }

    final lista = data['clientes'];
    if (lista is! List) throw _invalidResponse(response.statusCode);

    return lista
        .whereType<Map<String, dynamic>>()
        .map(ClienteModel.fromJson)
        .toList();
  }

  Future<ClienteModel> createCliente(ClienteRequest request) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.clients,
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = _validateObject(response, expectedStatus: 201);
    return ClienteModel.fromJson(
      (data['cliente'] ?? data) as Map<String, dynamic>,
    );
  }

  Future<ClienteModel> updateCliente(String id, ClienteRequest request) async {
    final response = await _dio.put<dynamic>(
      ApiEndpoints.client(id),
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = _validateObject(response, expectedStatus: 200);
    return ClienteModel.fromJson(
      (data['cliente'] ?? data) as Map<String, dynamic>,
    );
  }

  Future<void> deleteCliente(String id) async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.client(id),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    if (response.statusCode == null ||
        response.statusCode! < 200 ||
        response.statusCode! >= 300) {
      throw _invalidResponse(response.statusCode);
    }
  }

  Map<String, dynamic> _validateObject(
    Response<dynamic> response, {
    required int expectedStatus,
  }) {
    final data = response.data;
    if (response.statusCode != expectedStatus ||
        data is! Map<String, dynamic> ||
        data['ok'] != true) {
      throw _invalidResponse(response.statusCode);
    }
    return data;
  }

  ApiException _invalidResponse(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}
