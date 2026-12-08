import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/api_auth_mode.dart';
import '../../../../core/network/api_response.dart';
import '../../domain/entities/product.dart';
import '../models/product_model.dart';

class ProductRemoteDataSource {
  /// Máximo por página de `GET /productos` (contrato OpenAPI).
  static const perPage = 100;

  final Dio _dio;

  ProductRemoteDataSource(this._dio);

  Future<List<Product>> fetchProducts({String? query}) async {
    final text = query?.trim();
    final response = await _dio.get<dynamic>(
      ApiEndpoints.products,
      queryParameters: {
        'por_pagina': perPage,
        if (text != null && text.isNotEmpty) 'q': text,
      },
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response);
    final list = data['productos'];
    if (list is! List) throw ApiResponse.invalid(response.statusCode);

    return ApiResponse.parse(
      response.statusCode,
      () => list
          .whereType<Map<String, dynamic>>()
          .map(ProductModel.fromJson)
          .toList(),
    );
  }

  Future<Product> create(ProductInput input) async {
    final response = await _dio.post<dynamic>(
      ApiEndpoints.products,
      data: ProductModel.toJson(input),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response, statuses: const [200, 201]);
    final product = data['producto'];
    if (product is! Map<String, dynamic>) {
      throw ApiResponse.invalid(response.statusCode);
    }
    return ApiResponse.parse(
      response.statusCode,
      () => ProductModel.fromJson(product),
    );
  }

  /// El contrato documenta `200 Actualizado` sin esquema: si la respuesta no
  /// trae el producto, se reconstruye con lo enviado.
  Future<Product> update(String id, ProductInput input) async {
    final response = await _dio.put<dynamic>(
      ApiEndpoints.product(id),
      data: ProductModel.toJson(input, forUpdate: true),
      options: ApiAuth.options(ApiAuthMode.session),
    );

    final data = ApiResponse.requireOk(response);
    final product = data['producto'];
    if (product is Map<String, dynamic>) {
      return ApiResponse.parse(
        response.statusCode,
        () => ProductModel.fromJson(product),
      );
    }

    String? optional(String value) =>
        value.trim().isEmpty ? null : value.trim();

    return Product(
      id: id,
      nombre: input.nombre.trim(),
      precio: input.precio,
      codigo: optional(input.codigo),
      descripcion: optional(input.descripcion),
      categoria: optional(input.categoria),
      tasaItbis: input.tasaItbis,
      kind: input.kind,
      activo: input.activo,
    );
  }

  Future<void> delete(String id) async {
    final response = await _dio.delete<dynamic>(
      ApiEndpoints.product(id),
      options: ApiAuth.options(ApiAuthMode.session),
    );
    ApiResponse.requireOk(response);
  }
}
