class TenantModel {
  final String id;
  final String name;
  final String? role;

  const TenantModel({required this.id, required this.name, this.role});

  factory TenantModel.fromJson(Map<String, dynamic> json) {
    return TenantModel(
      id: json['id'] as String,
      name: json['name'] as String,
      role: json['role'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'name': name, 'role': role};
  }

  bool get isOwner => role == 'owner';

  bool get isHr => role == 'hr';

  bool get isEmployee => role == 'employee';

  bool get canAccessAdminDashboard => isOwner || isHr;
}
