import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_storage.dart';
import '../../auth/providers/auth_providers.dart';
import '../models/tenant_model.dart';
import '../repositories/tenant_repository.dart';
import 'tenant_dependencies.dart';
import 'tenant_state.dart';

class TenantController extends Notifier<TenantState> {
  late TenantRepository _repository;
  late SecureStorage _storage;

  @override
  TenantState build() {
    _repository = ref.read(tenantRepositoryProvider);
    _storage = ref.read(secureStorageProvider);

    return const TenantState(status: TenantStatus.initial);
  }

  Future<void> loadTenants() async {
    state = const TenantState(status: TenantStatus.loading);

    try {
      final tenants = await _repository.getTenants();

      if (tenants.isEmpty) {
        state = const TenantState(
          status: TenantStatus.error,
          errorMessage: 'Akun belum memiliki tenant.',
        );
        return;
      }

      final savedTenantId = await _storage.getTenantId();

      if (savedTenantId != null && savedTenantId.isNotEmpty) {
        final savedTenantExists = tenants.any(
          (tenant) => tenant.id == savedTenantId,
        );

        if (savedTenantExists) {
          try {
            final currentTenant = await _repository.getCurrentTenant();

            if (currentTenant.id == savedTenantId) {
              state = TenantState(
                status: TenantStatus.selected,
                tenants: tenants,
                currentTenant: currentTenant,
              );
              return;
            }
          } on DioException catch (e) {
            if (e.response?.statusCode == 401 ||
                e.response?.statusCode == 403) {
              await _repository.clearTenant();
            } else {
              state = TenantState(
                status: TenantStatus.error,
                tenants: tenants,
                errorMessage: 'Gagal memverifikasi tenant. Periksa koneksi.',
              );
              return;
            }
          }
        } else {
          await _repository.clearTenant();
        }
      }

      if (tenants.length == 1) {
        await selectTenant(tenants.first);
        return;
      }

      state = TenantState(
        status: TenantStatus.selectionRequired,
        tenants: tenants,
      );
    } catch (error) {
      state = TenantState(
        status: TenantStatus.error,
        errorMessage: 'Gagal mengambil daftar tenant: $error',
      );
    }
  }

  Future<void> selectTenant(TenantModel tenant) async {
    state = TenantState(status: TenantStatus.loading, tenants: state.tenants);

    try {
      final currentTenant = await _repository.selectTenant(tenant);

      state = TenantState(
        status: TenantStatus.selected,
        tenants: state.tenants,
        currentTenant: currentTenant,
      );
    } catch (error) {
      state = TenantState(
        status: TenantStatus.error,
        tenants: state.tenants,
        errorMessage: 'Gagal memilih tenant: $error',
      );
    }
  }

  Future<void> clearTenant() async {
    await _repository.clearTenant();

    state = TenantState(
      status: TenantStatus.selectionRequired,
      tenants: state.tenants,
    );
  }
}
