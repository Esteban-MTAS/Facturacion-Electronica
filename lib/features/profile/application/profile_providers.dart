import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../../auth/domain/entities/auth_user.dart';
import '../data/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(apiClientProvider));
});

/// Datos actuales del usuario (`GET /auth/me`), con la foto de perfil.
final profileProvider = FutureProvider.autoDispose<AuthUser>((ref) {
  return ref.read(profileRepositoryProvider).fetchMe();
});
