import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../domain/news.dart';

class NewsRepositoryImpl implements NewsRepository {
  final Dio _dio;

  NewsRepositoryImpl(this._dio);

  static NewsItem fromJson(Map<String, dynamic> json) {
    final id = JsonRead.integer(json['id'], fallback: -1);
    if (id < 0) throw const FormatException('Noticia sin id.');
    return NewsItem(
      id: id,
      titulo: JsonRead.requiredText(json, 'titulo'),
      descripcion: JsonRead.text(json['descripcion']) ?? '',
      imagen: JsonRead.text(json['imagen']),
      fecha: JsonRead.date(json['fecha']),
      url: JsonRead.text(json['url']),
      contenido: JsonRead.text(json['contenido']),
    );
  }

  @override
  Future<NewsPage> fetchPage({int page = 1, int perPage = 10}) =>
      guardApi(() async {
        final response = await _dio.get<dynamic>(
          ApiEndpoints.news,
          queryParameters: {'pagina': page, 'por_pagina': perPage},
          options: ApiAuth.options(ApiAuthMode.matricula),
        );
        final data = ApiResponse.requireOk(response);
        final list = data['noticias'];
        if (list is! List) throw ApiResponse.invalid(response.statusCode);
        return ApiResponse.parse(response.statusCode, () {
          final noticias = list
              .whereType<Map<String, dynamic>>()
              .map(fromJson)
              .toList();
          return NewsPage(
            noticias: noticias,
            total: JsonRead.integer(data['total'], fallback: noticias.length),
          );
        });
      });

  @override
  Future<NewsItem> fetchDetail(int id) => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.newsDetail(id),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );
    final data = ApiResponse.requireOk(response);
    final noticia = data['noticia'];
    if (noticia is! Map<String, dynamic>) {
      throw ApiResponse.invalid(response.statusCode);
    }
    return ApiResponse.parse(response.statusCode, () => fromJson(noticia));
  });
}
