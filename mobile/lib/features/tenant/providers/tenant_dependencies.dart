import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../data/tenant_remote_data_source.dart';
import '../repositories/tenant_repository.dart';

final tenantRemoteDataSourceProvider = Provider<TenantRemoteDataSource>((ref) {
  final apiClient = ref.watch(apiClientProvider);

  return TenantRemoteDataSource(apiClient.dio);
});

final tenantRepositoryProvider = Provider<TenantRepository>((ref) {
  return TenantRepository(
    remoteDataSource: ref.watch(tenantRemoteDataSourceProvider),
    secureStorage: ref.watch(secureStorageProvider),
  );
});
