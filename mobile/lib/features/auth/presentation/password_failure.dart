import 'package:dio/dio.dart';

/// Menjelaskan kegagalan permintaan kata sandi tanpa pesan bahasa Inggris.
String describePasswordFailure(Object error, {required String invalidInput}) {
  if (error is! DioException) {
    return 'Terjadi kesalahan. Silakan coba kembali.';
  }
  final body = error.response?.data;
  if (body is Map && body['code'] == 'CURRENT_PASSWORD_INVALID') {
    return 'Kata sandi saat ini salah.';
  }
  return switch (error.response?.statusCode) {
    401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
    422 => invalidInput,
    429 => 'Terlalu banyak percobaan. Tunggu sebentar, lalu coba lagi.',
    null => 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
    _ => 'Terjadi kesalahan. Silakan coba kembali.',
  };
}
