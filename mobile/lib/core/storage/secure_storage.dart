import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorage {
  static const _storage = FlutterSecureStorage();

  static const String _tokenKey = 'auth_token';
  static const String _tenantIdKey = 'tenant_id';

  /// Token yang hanya berlaku sampai aplikasi ditutup.
  String? _temporaryToken;

  /// Karyawan tidak mencentang "Ingat saya".
  bool get isTemporarySession => _temporaryToken != null;

  Future<void> saveToken(String token, {bool remember = true}) async {
    if (remember) {
      await _storage.write(key: _tokenKey, value: token);
      _temporaryToken = null;
    } else {
      await _storage.delete(key: _tokenKey);
      _temporaryToken = token;
    }
  }

  Future<String?> getToken() async {
    return _temporaryToken ?? await _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    _temporaryToken = null;
    await _storage.delete(key: _tokenKey);
  }

  Future<void> saveTenantId(String tenantId) async {
    await _storage.write(key: _tenantIdKey, value: tenantId);
  }

  Future<String?> getTenantId() async {
    return _storage.read(key: _tenantIdKey);
  }

  Future<void> clearSession() async {
    _temporaryToken = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _tenantIdKey);
  }

  Future<void> deleteTenantId() async {
    await _storage.delete(key: _tenantIdKey);
  }

  Future<bool> hasPendingAttendance(String tenantId, String employeeId) async {
    return await _storage.read(key: _attendanceKey(tenantId, employeeId)) !=
        null;
  }

  Future<void> markPendingAttendance(String tenantId, String employeeId) async {
    await _storage.write(key: _attendanceKey(tenantId, employeeId), value: '1');
  }

  Future<void> clearPendingAttendance(
    String tenantId,
    String employeeId,
  ) async {
    await _storage.delete(key: _attendanceKey(tenantId, employeeId));
  }

  String _attendanceKey(String tenantId, String employeeId) =>
      'attendance_pending:$tenantId:$employeeId';
}
