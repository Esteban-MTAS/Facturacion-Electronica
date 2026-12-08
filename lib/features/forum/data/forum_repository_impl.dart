import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_auth_mode.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/json_read.dart';
import '../domain/forum.dart';

class ForumRepositoryImpl implements ForumRepository {
  final Dio _dio;

  ForumRepositoryImpl(this._dio);

  static ForumQuestion questionFromJson(Map<String, dynamic> json) {
    final respuestas = [
      for (final r in JsonRead.objects(json['respuestas']))
        ForumAnswer(
          id: JsonRead.text(r['id']) ?? '',
          contenido: JsonRead.text(r['contenido']) ?? '',
          autor: JsonRead.text(r['autor']) ?? 'Anónimo',
          autorFotoUrl: JsonRead.text(r['autor_foto_url']),
          creado: JsonRead.date(r['creado']),
        ),
    ];
    return ForumQuestion(
      id: JsonRead.requiredText(json, 'id'),
      titulo: JsonRead.requiredText(json, 'titulo'),
      contenido: JsonRead.text(json['contenido']) ?? '',
      autor: JsonRead.text(json['autor']) ?? 'Anónimo',
      autorFotoUrl: JsonRead.text(json['autor_foto_url']),
      matricula: JsonRead.text(json['matricula']),
      totalRespuestas: JsonRead.integer(
        json['total_respuestas'],
        fallback: respuestas.length,
      ),
      creado: JsonRead.date(json['creado']),
      respuestas: respuestas,
    );
  }

  @override
  Future<List<ForumQuestion>> fetchQuestions({
    String? search,
    bool mine = false,
  }) => guardApi(() async {
    final text = search?.trim();
    final response = await _dio.get<dynamic>(
      ApiEndpoints.forumQuestions,
      queryParameters: {
        if (text != null && text.isNotEmpty) 'buscar': text,
        'alcance': mine ? 'matricula' : 'todos',
      },
      options: ApiAuth.options(ApiAuthMode.matricula),
    );
    final data = ApiResponse.requireOk(response);
    final list = data['preguntas'];
    if (list is! List) throw ApiResponse.invalid(response.statusCode);
    return ApiResponse.parse(
      response.statusCode,
      () =>
          list.whereType<Map<String, dynamic>>().map(questionFromJson).toList(),
    );
  });

  @override
  Future<ForumQuestion> fetchQuestion(String id) => guardApi(() async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.forumQuestion(id),
      options: ApiAuth.options(ApiAuthMode.matricula),
    );
    final data = ApiResponse.requireOk(response);
    final pregunta = data['pregunta'];
    if (pregunta is! Map<String, dynamic>) {
      throw ApiResponse.invalid(response.statusCode);
    }
    return ApiResponse.parse(
      response.statusCode,
      () => questionFromJson(pregunta),
    );
  });

  @override
  Future<void> ask({required String titulo, required String contenido}) =>
      guardApi(() async {
        final response = await _dio.post<dynamic>(
          ApiEndpoints.forumQuestions,
          data: {'titulo': titulo.trim(), 'contenido': contenido.trim()},
          options: ApiAuth.options(ApiAuthMode.session),
        );
        ApiResponse.requireOk(response, statuses: const [200, 201]);
      });

  @override
  Future<void> answer(String questionId, {required String contenido}) =>
      guardApi(() async {
        final response = await _dio.post<dynamic>(
          ApiEndpoints.forumAnswers(questionId),
          data: {'contenido': contenido.trim()},
          options: ApiAuth.options(ApiAuthMode.session),
        );
        ApiResponse.requireOk(response, statuses: const [200, 201]);
      });
}
