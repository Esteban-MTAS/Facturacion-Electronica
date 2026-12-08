import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../models/cliente_model.dart';
import '../models/cliente_request.dart';
import '../models/contribuyente_model.dart';

class ClienteRemoteDataSource {
  /// Máximo que admite `GET /clientes` por página (contrato OpenAPI).
  static const porPaginaMaximo = 100;

  final Dio _dio;
  ClienteRemoteDataSource(this._dio);

  Future<List<ClienteModel>> fetchClientes({String? busqueda}) async {
    final texto = busqueda?.trim();
    final response = await _dio.get<dynamic>(
      ApiEndpoints.clients,
      queryParameters: {
        'por_pagina': porPaginaMaximo,
        if (texto != null && texto.isNotEmpty) 'q': texto,
      },
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = _validateObject(response, expectedStatuses: const [200]);
    final lista = data['clientes'];
    if (lista is! List) throw _invalidResponse(response.statusCode);

    return _parse(
      response.statusCode,
      () => lista
          .whereType<Map<String, dynamic>>()
          .map(ClienteModel.fromJson)
          .toList(),
    );
  }

  Future<ClienteModel> createCliente(ClienteRequest request) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.clients,
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = _validateObject(response, expectedStatuses: const [200, 201]);
    final cliente = data['cliente'];
    if (cliente is! Map<String, dynamic>) {
      throw _invalidResponse(response.statusCode);
    }
    return _parse(response.statusCode, () => ClienteModel.fromJson(cliente));
  }

  /// El contrato solo documenta `200 Actualizado` sin esquema. Si la API no
  /// devuelve el cliente, se reconstruye con los datos que se enviaron.
  Future<ClienteModel> updateCliente(String id, ClienteRequest request) async {
    final response = await _dio.put<dynamic>(
      ApiEndpoints.client(id),
      data: request.toJson(),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = _validateObject(response, expectedStatuses: const [200]);
    final cliente = data['cliente'];
    if (cliente is Map<String, dynamic>) {
      return _parse(response.statusCode, () => ClienteModel.fromJson(cliente));
    }

    return ClienteModel(
      id: id,
      nombre: request.nombre.trim(),
      rncCedula: request.rncCedula.trim(),
      correo: _nullIfEmpty(request.correo),
      telefono: _nullIfEmpty(request.telefono),
      direccion: _nullIfEmpty(request.direccion),
    );
  }

  Future<void> deleteCliente(String id) async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.client(id),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    _validateObject(response, expectedStatuses: const [200]);
  }

  /// `GET /rnc/{rnc}`: el contrato exige autenticación por matrícula.
  Future<ContribuyenteModel> fetchContribuyente(String rnc) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.rnc(rnc),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );

    final data = _validateObject(response, expectedStatuses: const [200]);
    final contribuyente = data['contribuyente'];
    if (contribuyente is! Map<String, dynamic>) {
      throw _invalidResponse(response.statusCode);
    }
    return _parse(
      response.statusCode,
      () => ContribuyenteModel.fromJson(contribuyente),
    );
  }

  Map<String, dynamic> _validateObject(
    Response<dynamic> response, {
    required List<int> expectedStatuses,
  }) {
    final data = response.data;
    if (!expectedStatuses.contains(response.statusCode) ||
        data is! Map<String, dynamic> ||
        data['ok'] != true) {
      throw _invalidResponse(response.statusCode);
    }
    return data;
  }

  T _parse<T>(int? statusCode, T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _invalidResponse(statusCode);
    } on TypeError {
      throw _invalidResponse(statusCode);
    }
  }

  static String? _nullIfEmpty(String? value) {
    final text = value?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  ApiException _invalidResponse(int? statusCode) {
    return ApiException(
      message: 'La respuesta del servidor no es válida.',
      code: 'INVALID_RESPONSE',
      statusCode: statusCode,
    );
  }
}
