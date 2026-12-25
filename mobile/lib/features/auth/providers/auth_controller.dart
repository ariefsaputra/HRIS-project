import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_storage.dart';
import '../models/login_request.dart';
import '../repositories/auth_repository.dart';
import 'auth_providers.dart';
import 'auth_state.dart';
import 'package:flutter/foundation.dart';

class AuthController extends Notifier<AuthState> {
  late AuthRepository _repository;
  late SecureStorage _storage;

  @override
  AuthState build() {
    _repository = ref.read(authRepositoryProvider);
    _storage = ref.read(secureStorageProvider);

    final client = ref.read(apiClientProvider);
    client.onSessionExpired = _expireSession;
    ref.onDispose(() => client.onSessionExpired = null);

    return const AuthState(status: AuthStatus.initializing);
  }

  Future<void> login(LoginRequest request, {bool rememberMe = true}) async {
    state = const AuthState(status: AuthStatus.loading);

    try {
      final response = await _repository.login(request, rememberMe: rememberMe);

      state = AuthState(status: AuthStatus.authenticated, user: response.user);
    } on DioException catch (e, stackTrace) {
      debugPrint('LOGIN DIO ERROR: ${e.message}');
      debugPrint('LOGIN STATUS: ${e.response?.statusCode}');
      debugPrint('LOGIN RESPONSE: ${e.response?.data}');
      debugPrint('LOGIN TYPE: ${e.type}');
      debugPrintStack(stackTrace: stackTrace);

      state = AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: _getLoginErrorMessage(e),
      );
    } catch (e, stackTrace) {
      debugPrint('LOGIN UNEXPECTED ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);

      state = const AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Terjadi kesalahan. Silakan coba kembali.',
      );
    }
  }

  Future<void> restoreSession() async {
    state = const AuthState(status: AuthStatus.initializing);

    try {
      final token = await _storage.getToken();

      if (token == null || token.isEmpty) {
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      final user = await _repository.getMe();

      state = AuthState(status: AuthStatus.authenticated, user: user);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.clearSession();

        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }

      state = AuthState(
        status: AuthStatus.error,
        errorMessage: _getErrorMessage(e),
      );
    } catch (_) {
      state = const AuthState(
        status: AuthStatus.error,
        errorMessage: 'Gagal memulihkan sesi. Periksa koneksi internet.',
      );
    }
  }

  Future<void> logout() async {
    try {
      await _repository.logout();
    } finally {
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<void> _expireSession() async {
    // Pemulihan sesi menangani token kedaluwarsa sendiri.
    if (state.status != AuthStatus.authenticated) return;
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      errorMessage: 'Sesi berakhir. Silakan masuk kembali.',
    );
    try {
      await _storage.clearSession();
    } catch (error) {
      debugPrint('CLEAR SESSION ERROR: ${error.runtimeType}');
    }
  }

  /// Server menjawab dalam bahasa Inggris, jadi pesannya tidak ditampilkan.
  String _getLoginErrorMessage(DioException e) =>
      switch (e.response?.statusCode) {
        401 => 'Email atau kata sandi salah, atau akun belum aktif.',
        422 => 'Periksa kembali email dan kata sandi Anda.',
        429 =>
          'Terlalu banyak percobaan masuk. Tunggu sebentar, lalu coba lagi.',
        null => _getErrorMessage(e),
        _ => 'Terjadi kesalahan. Silakan coba kembali.',
      };

  String _getErrorMessage(DioException e) {
    final data = e.response?.data;

    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }

    if (e.response?.statusCode == 401) {
      return 'Email atau password tidak valid.';
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Tidak dapat terhubung ke server.';
    }

    return 'Terjadi kesalahan. Silakan coba kembali.';
  }
}
