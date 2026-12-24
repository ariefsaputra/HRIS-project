import '../../../core/storage/secure_storage.dart';
import '../data/tenant_remote_data_source.dart';
import '../models/tenant_model.dart';

class TenantRepository {
  final TenantRemoteDataSource remoteDataSource;
  final SecureStorage secureStorage;

  TenantRepository({
    required this.remoteDataSource,
    required this.secureStorage,
  });

  Future<List<TenantModel>> getTenants() {
    return remoteDataSource.getTenants();
  }

  Future<TenantModel> getCurrentTenant() {
    return remoteDataSource.getCurrentTenant();
  }

  Future<TenantModel> selectTenant(TenantModel tenant) async {
    await secureStorage.saveTenantId(tenant.id);

    final currentTenant = await remoteDataSource.getCurrentTenant();

    if (currentTenant.id != tenant.id) {
      await secureStorage.deleteTenantId();
      throw Exception('Tenant yang dipilih tidak sesuai.');
    }

    return currentTenant;
  }

  Future<void> clearTenant() async {
    await secureStorage.deleteTenantId();
  }
}
