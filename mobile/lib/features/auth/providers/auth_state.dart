import '../models/user_model.dart';

enum AuthStatus { initializing, unauthenticated, loading, authenticated, error }

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;

  const AuthState({required this.status, this.user, this.errorMessage});

  bool get isAuthenticated => status == AuthStatus.authenticated;

  bool get isLoading =>
      status == AuthStatus.loading || status == AuthStatus.initializing;
}
