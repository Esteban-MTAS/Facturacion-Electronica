import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/api_exception.dart';
import '../../../shared/formatting/app_date.dart';
import '../../../shared/widgets/app_feedback.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/search_box.dart';
import '../application/forum_providers.dart';
import '../domain/forum.dart';
import 'forum_routes.dart';
import '../../../shared/widgets/fields_on_background.dart';

/// Foro de la comunidad (COM-003): preguntas de todos los estudiantes.
class ForumListScreen extends ConsumerStatefulWidget {
  const ForumListScreen({super.key});

  @override
  ConsumerState<ForumListScreen> createState() => _ForumListScreenState();
}

class _ForumListScreenState extends ConsumerState<ForumListScreen> {
  ForumFilter _filter = const ForumFilter();

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(forumQuestionsProvider(_filter));

    return Scaffold(
      appBar: AppBar(title: const Text('Foro')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-foro',
        onPressed: () async {
          final created = await context.push<bool>(ForumRoutes.ask);
          if (created == true) ref.invalidate(forumQuestionsProvider);
        },
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Preguntar'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SearchBox(
              hint: 'Buscar preguntas',
              onSearch: (q) => setState(
                () => _filter = ForumFilter(search: q, mine: _filter.mine),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Toda la comunidad'),
                  selected: !_filter.mine,
                  onSelected: (_) => setState(
                    () => _filter = ForumFilter(search: _filter.search),
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Mi grupo'),
                  selected: _filter.mine,
                  onSelected: (_) => setState(
                    () => _filter = ForumFilter(
                      search: _filter.search,
                      mine: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () =>
                  const LoadingView(mensaje: 'Cargando preguntas...'),
              error: (e, _) => ErrorView(
                mensaje: e is ApiException
                    ? e.message
                    : 'No se pudieron cargar las preguntas.',
                onReintentar: () =>
                    ref.invalidate(forumQuestionsProvider(_filter)),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyStateView(
                      icono: Icons.forum_outlined,
                      mensaje: 'No hay preguntas aquí todavía. Sé el primero en preguntar.',
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.refresh(forumQuestionsProvider(_filter).future),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _QuestionCard(
                          question: list[i],
                          onTap: () =>
                              context.push(ForumRoutes.detail(list[i].id)),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final String? url;
  final double radius;

  const _Avatar({required this.name, this.url, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      foregroundImage: url == null ? null : NetworkImage(url!),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: Text(initial),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final ForumQuestion question;
  final VoidCallback onTap;

  const _QuestionCard({required this.question, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = question.totalRespuestas;
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(question.titulo, style: theme.textTheme.titleSmall),
              if (question.contenido.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  question.contenido,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  _Avatar(
                    name: question.autor,
                    url: question.autorFotoUrl,
                    radius: 11,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        question.autor,
                        if (question.creado != null)
                          AppDate.short(question.creado!),
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 16,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    n == 1 ? '1 respuesta' : '$n respuestas',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nueva pregunta.
class ForumAskScreen extends ConsumerStatefulWidget {
  const ForumAskScreen({super.key});

  @override
  ConsumerState<ForumAskScreen> createState() => _ForumAskScreenState();
}

class _ForumAskScreenState extends ConsumerState<ForumAskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(forumRepositoryProvider)
          .ask(titulo: _title.text, contenido: _body.text);
      if (!mounted) return;
      showAppMessage(context, 'Pregunta publicada.');
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva pregunta')),
      body: FieldsOnBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFormField(
                  controller: _title,
                  maxLength: 150,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Pregunta',
                    hintText: '¿Qué diferencia hay entre e-CF 31 y 32?',
                  ),
                  validator: (v) => (v?.trim().length ?? 0) < 5
                      ? 'Escribe tu pregunta (al menos 5 caracteres).'
                      : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _body,
                  minLines: 4,
                  maxLines: 10,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Detalles',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true)
                      ? 'Explica un poco más tu pregunta.'
                      : null,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  texto: 'Publicar pregunta',
                  cargando: _sending,
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pregunta con sus respuestas y el campo para responder.
class ForumQuestionScreen extends ConsumerStatefulWidget {
  final String questionId;

  const ForumQuestionScreen({super.key, required this.questionId});

  @override
  ConsumerState<ForumQuestionScreen> createState() =>
      _ForumQuestionScreenState();
}

class _ForumQuestionScreenState extends ConsumerState<ForumQuestionScreen> {
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      await ref
          .read(forumRepositoryProvider)
          .answer(widget.questionId, contenido: text);
      _reply.clear();
      ref.invalidate(forumQuestionProvider(widget.questionId));
      ref.invalidate(forumQuestionsProvider);
      if (mounted) showAppMessage(context, 'Respuesta publicada.');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(forumQuestionProvider(widget.questionId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pregunta')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: async.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  mensaje: e is ApiException
                      ? e.message
                      : 'No se pudo cargar la pregunta.',
                  onReintentar: () =>
                      ref.invalidate(forumQuestionProvider(widget.questionId)),
                ),
                data: (q) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(q.titulo, style: theme.textTheme.titleLarge),
                            const SizedBox(height: 8),
                            Text(q.contenido, style: theme.textTheme.bodyLarge),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                _Avatar(name: q.autor, url: q.autorFotoUrl),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    [
                                      q.autor,
                                      if (q.creado != null)
                                        AppDate.withTime(q.creado!),
                                    ].join('  ·  '),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.respuestas.isEmpty
                          ? 'Sin respuestas todavía'
                          : q.respuestas.length == 1
                          ? '1 respuesta'
                          : '${q.respuestas.length} respuestas',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    for (final r in q.respuestas)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Avatar(name: r.autor, url: r.autorFotoUrl),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      [
                                        r.autor,
                                        if (r.creado != null)
                                          AppDate.withTime(r.creado!),
                                      ].join('  ·  '),
                                      style: theme.textTheme.labelMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(r.contenido),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Material(
              color: theme.colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _reply,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Escribe una respuesta',
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _sending
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton.filled(
                            tooltip: 'Responder',
                            onPressed: _send,
                            icon: const Icon(Icons.send_rounded),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
