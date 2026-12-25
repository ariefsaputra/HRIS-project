import '../data/auth_remote_data_source.dart';
import '../models/auth_response.dart';
import '../models/login_request.dart';
import '../models/user_model.dart';
import '../../../core/storage/secure_storage.dart';

class AuthRepository {
  final AuthRemoteDataSource remoteDataSource;
  final SecureStorage secureStorage;

  AuthRepository({required this.remoteDataSource, required this.secureStorage});

  Future<AuthResponse> login(
    LoginRequest request, {
    bool rememberMe = true,
  }) async {
    final authResponse = await remoteDataSource.login(request);

    await secureStorage.saveToken(authResponse.token, remember: rememberMe);

    return authResponse;
  }

  Future<UserModel> getMe() async {
    return remoteDataSource.getMe();
  }

  Future<void> requestPasswordReset(String email) =>
      remoteDataSource.requestPasswordReset(email);

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => remoteDataSource.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );

  Future<void> logout() async {
    try {
      await remoteDataSource.logout();
    } finally {
      await secureStorage.clearSession();
    }
  }
}
