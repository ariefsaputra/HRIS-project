import 'package:dio/dio.dart';

import '../models/auth_response.dart';
import '../models/login_request.dart';
import '../models/user_model.dart';

class AuthRemoteDataSource {
  final Dio dio;

  AuthRemoteDataSource(this.dio);

  Future<AuthResponse> login(LoginRequest request) async {
    final response = await dio.post('/auth/login', data: request.toJson());

    return AuthResponse.fromJson(Map<String, dynamic>.from(response.data));
  }

  Future<UserModel> getMe() async {
    final response = await dio.get('/auth/me');

    final responseData = Map<String, dynamic>.from(response.data);

    final data = Map<String, dynamic>.from(responseData['data']);

    return UserModel.fromJson(data);
  }

  Future<void> logout() async {
    await dio.post('/auth/logout');
  }

  Future<void> requestPasswordReset(String email) =>
      dio.post<void>('/auth/password/forgot', data: {'email': email});

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => dio.put<void>(
    '/auth/password',
    data: {
      'current_password': currentPassword,
      'password': newPassword,
      'password_confirmation': newPassword,
    },
  );
}
