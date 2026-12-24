import '../models/tenant_model.dart';

enum TenantStatus { initial, loading, selectionRequired, selected, error }

class TenantState {
  final TenantStatus status;
  final List<TenantModel> tenants;
  final TenantModel? currentTenant;
  final String? errorMessage;

  const TenantState({
    required this.status,
    this.tenants = const [],
    this.currentTenant,
    this.errorMessage,
  });

  bool get hasTenant =>
      status == TenantStatus.selected && currentTenant != null;

  bool get requiresSelection => status == TenantStatus.selectionRequired;
}
