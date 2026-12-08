import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client_provider.dart';
import '../data/datasources/cliente_remote_data_source.dart';
import '../data/repositories/cliente_repository_impl.dart';
import '../domain/repositories/cliente_repository.dart';

final clienteRemoteDataSourceProvider = Provider<ClienteRemoteDataSource>((
  ref,
) {
  final dio = ref.watch(apiClientProvider);
  return ClienteRemoteDataSource(dio);
});

final clienteRepositoryProvider = Provider<ClienteRepository>((ref) {
  return ClienteRepositoryImpl(ref.watch(clienteRemoteDataSourceProvider));
});
