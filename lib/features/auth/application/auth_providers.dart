import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../../../core/storage/storage_providers.dart';

import '../data/datasources/auth_local_data_source.dart';
import '../data/datasources/auth_remote_data_source.dart';
import '../data/datasources/auth_session_remote_data_source.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../domain/repositories/auth_repository.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  final dio = ref.watch(apiClientProvider);

  return AuthRemoteDataSource(dio);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final remoteDataSource = ref.watch(authRemoteDataSourceProvider);

  return AuthRepositoryImpl(remoteDataSource);
});

final authLocalDataSourceProvider = Provider<AuthLocalDataSource>((ref) {
  final storage = ref.watch(secureStorageServiceProvider);

  return AuthLocalDataSource(storage);
});

final authSessionRemoteDataSourceProvider =
    Provider<AuthSessionRemoteDataSource>((ref) {
      final dio = ref.watch(apiClientProvider);

      return AuthSessionRemoteDataSource(dio);
    });

final authLogoutRemoteDataSourceProvider = Provider<AuthLogoutRemoteDataSource>(
  (ref) {
    final dio = ref.watch(apiClientProvider);

    return AuthLogoutRemoteDataSource(dio);
  },
);
