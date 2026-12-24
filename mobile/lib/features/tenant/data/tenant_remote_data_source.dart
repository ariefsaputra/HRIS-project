import 'package:dio/dio.dart';

import '../models/tenant_model.dart';

class TenantRemoteDataSource {
  final Dio dio;

  TenantRemoteDataSource(this.dio);

  Future<List<TenantModel>> getTenants() async {
    final response = await dio.get('/tenants');

    final responseData = Map<String, dynamic>.from(response.data);

    final data = responseData['data'] as List;

    return data.map((item) {
      return TenantModel.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  Future<TenantModel> getCurrentTenant() async {
    final response = await dio.get('/tenants/current');

    final responseData = Map<String, dynamic>.from(response.data);

    final data = Map<String, dynamic>.from(responseData['data']);

    return TenantModel.fromJson(data);
  }
}
