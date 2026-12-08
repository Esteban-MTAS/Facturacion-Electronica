/// Respuesta a una pregunta del foro.
class ForumAnswer {
  final String id;
  final String contenido;
  final String autor;
  final String? autorFotoUrl;
  final DateTime? creado;

  const ForumAnswer({
    required this.id,
    required this.contenido,
    required this.autor,
    this.autorFotoUrl,
    this.creado,
  });
}

/// Pregunta de la comunidad (`Pregunta`).
class ForumQuestion {
  final String id;
  final String titulo;
  final String contenido;
  final String autor;
  final String? autorFotoUrl;
  final String? matricula;
  final int totalRespuestas;
  final DateTime? creado;

  /// Solo en el detalle.
  final List<ForumAnswer> respuestas;

  const ForumQuestion({
    required this.id,
    required this.titulo,
    required this.contenido,
    required this.autor,
    this.autorFotoUrl,
    this.matricula,
    this.totalRespuestas = 0,
    this.creado,
    this.respuestas = const [],
  });
}

/// Foro (COM-003). Ver y buscar: matrícula; preguntar y responder: token de
/// sesión. Lanza `ApiException`.
abstract interface class ForumRepository {
  Future<List<ForumQuestion>> fetchQuestions({
    String? search,
    bool mine = false,
  });

  Future<ForumQuestion> fetchQuestion(String id);

  Future<void> ask({required String titulo, required String contenido});

  Future<void> answer(String questionId, {required String contenido});
}
