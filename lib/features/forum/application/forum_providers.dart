import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../data/forum_repository_impl.dart';
import '../domain/forum.dart';

final forumRepositoryProvider = Provider<ForumRepository>((ref) {
  return ForumRepositoryImpl(ref.watch(apiClientProvider));
});

/// Filtro de la lista: texto buscado y si solo se ven las del grupo.
class ForumFilter {
  final String search;
  final bool mine;

  const ForumFilter({this.search = '', this.mine = false});

  @override
  bool operator ==(Object other) =>
      other is ForumFilter && other.search == search && other.mine == mine;

  @override
  int get hashCode => Object.hash(search, mine);
}

final forumQuestionsProvider = FutureProvider.autoDispose
    .family<List<ForumQuestion>, ForumFilter>(
      (ref, filter) => ref
          .read(forumRepositoryProvider)
          .fetchQuestions(search: filter.search, mine: filter.mine),
    );

final forumQuestionProvider = FutureProvider.autoDispose
    .family<ForumQuestion, String>(
      (ref, id) => ref.read(forumRepositoryProvider).fetchQuestion(id),
    );
