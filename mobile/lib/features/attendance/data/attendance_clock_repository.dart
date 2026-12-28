import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/device_location_service.dart';
import '../../../core/storage/secure_storage.dart';
import '../../auth/providers/auth_providers.dart';
import '../../dashboard/data/employee_dashboard_repository.dart';

final attendanceClockRepositoryProvider = Provider<AttendanceClockRepository>(
  (ref) => AttendanceClockRepository(
    ref.watch(apiClientProvider).dio,
    ref.watch(secureStorageProvider),
  ),
);

enum AttendanceClockAction { clockIn, clockOut }

class AttendanceClockException implements Exception {
  final String message;

  const AttendanceClockException(this.message);
}

class AttendanceOutsideGeofenceException extends AttendanceClockException {
  const AttendanceOutsideGeofenceException()
    : super('Anda berada di luar area absensi yang diizinkan.');
}

class AttendanceEarlyDepartureException extends AttendanceClockException {
  const AttendanceEarlyDepartureException()
    : super('Belum jam pulang. Alasan pulang lebih awal wajib diisi.');
}

class AttendanceClockInReasonException extends AttendanceClockException {
  const AttendanceClockInReasonException()
    : super('Di luar jam absensi masuk. Alasan wajib diisi.');
}

class AttendanceClockSession {
  final String tenantId;
  final String employeeId;
  final String token;
  final bool pending;

  const AttendanceClockSession({
    required this.tenantId,
    required this.employeeId,
    required this.token,
    required this.pending,
  });

  AttendanceClockSession get recovered => AttendanceClockSession(
    tenantId: tenantId,
    employeeId: employeeId,
    token: token,
    pending: false,
  );
}

class AttendanceClockAttempt {
  final AttendanceClockSession session;
  final AttendanceClockAction action;
  final DeviceLocation location;
  final Uint8List _selfie;
  final String mimeSubtype;
  final String? outsideGeofenceReason;
  final String? earlyDepartureReason;
  final String? outsideWindowReason;
  final String idempotencyKey;
  bool _started = false;
  bool _uncertain = false;

  AttendanceClockAttempt({
    required this.session,
    required this.action,
    required this.location,
    required Uint8List selfie,
    required this.mimeSubtype,
    this.outsideGeofenceReason,
    this.earlyDepartureReason,
    this.outsideWindowReason,
  }) : _selfie = Uint8List.fromList(selfie),
       idempotencyKey = _newKey() {
    final accuracy = location.accuracy;
    if (!validCoordinates(location.point.latitude, location.point.longitude) ||
        accuracy == null ||
        !accuracy.isFinite ||
        accuracy <= 0 ||
        accuracy > 10000 ||
        location.capturedAt == null ||
        selfie.isEmpty ||
        selfie.length > 5242880 ||
        !{'jpeg', 'png', 'webp'}.contains(mimeSubtype) ||
        !_validReason(outsideGeofenceReason) ||
        !_validReason(earlyDepartureReason) ||
        !_validReason(outsideWindowReason)) {
      throw const AttendanceClockException(
        'Data lokasi atau selfie tidak valid. Ambil ulang dan coba lagi.',
      );
    }
  }

  bool get isPending => _started;

  static bool _validReason(String? reason) =>
      reason == null ||
      (reason.trim().isNotEmpty && reason.trim().length <= 1000);

  AttendanceClockAttempt withOutsideReason(String reason) =>
      _withReasons(outside: reason.trim());

  AttendanceClockAttempt withEarlyDepartureReason(String reason) =>
      _withReasons(early: reason.trim());

  AttendanceClockAttempt withOutsideWindowReason(String reason) =>
      _withReasons(window: reason.trim());

  AttendanceClockAttempt _withReasons({
    String? outside,
    String? early,
    String? window,
  }) => AttendanceClockAttempt(
    session: session,
    action: action,
    location: location,
    selfie: _selfie,
    mimeSubtype: mimeSubtype,
    outsideGeofenceReason: outside ?? outsideGeofenceReason,
    earlyDepartureReason: early ?? earlyDepartureReason,
    outsideWindowReason: window ?? outsideWindowReason,
  );

  static String _newKey() {
    final random = Random.secure();
    return List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}

class AttendanceClockRepository {
  final Dio _dio;
  final SecureStorage _storage;
  bool _sending = false;

  AttendanceClockRepository(this._dio, this._storage);

  Future<AttendanceClockSession> prepare(String tenantId) async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      throw const AttendanceClockException('Sesi tidak valid. Masuk kembali.');
    }
    final response = await _dio.get<Object?>(
      '/attendance/me/profile',
      options: Options(
        headers: {'X-Tenant-ID': tenantId, 'Authorization': 'Bearer $token'},
      ),
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid employee profile.');
    }
    final employeeId = (body['data'] as Map<String, dynamic>)['id'];
    final validId = RegExp(r'^[A-Za-z0-9-]+$');
    if (employeeId is! String ||
        !validId.hasMatch(employeeId) ||
        !validId.hasMatch(tenantId)) {
      throw const FormatException('Invalid employee or tenant identifier.');
    }
    return AttendanceClockSession(
      tenantId: tenantId,
      employeeId: employeeId,
      token: token,
      pending: await _storage.hasPendingAttendance(tenantId, employeeId),
    );
  }

  /// Resolves an uncertain submission from the authoritative server status.
  ///
  /// Nothing is resubmitted. If the earlier command still arrives afterwards,
  /// the server rejects a second punch for the same occurrence, so releasing
  /// the marker cannot record attendance twice.
  Future<EmployeeAttendanceToday> recover(
    AttendanceClockSession session,
  ) async {
    if (_sending) {
      throw const AttendanceClockException(
        'Pengiriman absensi sedang berlangsung.',
      );
    }
    _sending = true;
    try {
      if (await _storage.getToken() != session.token) {
        throw const AttendanceClockException('Sesi berubah. Masuk kembali.');
      }
      final response = await _dio.get<Object?>(
        '/attendance/me/today',
        options: Options(
          headers: {
            'X-Tenant-ID': session.tenantId,
            'Authorization': 'Bearer ${session.token}',
          },
        ),
      );
      final body = response.data;
      final data = body is Map<String, dynamic> ? body['data'] : null;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Invalid attendance today response.');
      }
      final today = EmployeeAttendanceToday.fromJson(data);
      await _storage.clearPendingAttendance(
        session.tenantId,
        session.employeeId,
      );
      return today;
    } finally {
      _sending = false;
    }
  }

  Future<void> send(AttendanceClockAttempt attempt) async {
    if (_sending) {
      throw const AttendanceClockException(
        'Pengiriman absensi sedang berlangsung.',
      );
    }
    _sending = true;
    try {
      final session = attempt.session;
      if (await _storage.getToken() != session.token) {
        throw const AttendanceClockException('Sesi berubah. Masuk kembali.');
      }
      if (!attempt._started) {
        if (await _storage.hasPendingAttendance(
          session.tenantId,
          session.employeeId,
        )) {
          throw const AttendanceClockException(
            'Hasil absensi sebelumnya belum pasti. Periksa status ke server sebelum mencoba lagi.',
          );
        }
        await _storage.markPendingAttendance(
          session.tenantId,
          session.employeeId,
        );
        attempt._started = true;
      }

      final form = FormData.fromMap({
        'latitude': attempt.location.point.latitude,
        'longitude': attempt.location.point.longitude,
        'accuracy_meters': attempt.location.accuracy,
        'captured_at': attempt.location.capturedAt!.toUtc().toIso8601String(),
        if (attempt.location.isMocked != null)
          'is_mock_location': attempt.location.isMocked! ? '1' : '0',
        if (attempt.outsideGeofenceReason != null)
          'outside_geofence_reason': attempt.outsideGeofenceReason,
        if (attempt.earlyDepartureReason != null)
          'early_departure_reason': attempt.earlyDepartureReason,
        if (attempt.outsideWindowReason != null)
          'outside_window_reason': attempt.outsideWindowReason,
        'selfie': MultipartFile.fromBytes(
          attempt._selfie,
          filename:
              'selfie.${attempt.mimeSubtype == 'jpeg' ? 'jpg' : attempt.mimeSubtype}',
          contentType: DioMediaType('image', attempt.mimeSubtype),
        ),
      });

      try {
        final response = await _dio.post<Object?>(
          attempt.action == AttendanceClockAction.clockIn
              ? '/attendance/me/clock-in'
              : '/attendance/me/clock-out',
          data: form,
          options: Options(
            headers: {
              'X-Tenant-ID': session.tenantId,
              'Authorization': 'Bearer ${session.token}',
              'Idempotency-Key': attempt.idempotencyKey,
            },
            contentType: 'multipart/form-data',
          ),
        );
        final body = response.data;
        final data = body is Map<String, dynamic> ? body['data'] : null;
        final expectedStatus = attempt.action == AttendanceClockAction.clockIn
            ? 'clocked_in'
            : 'completed';
        if (data is! Map<String, dynamic> ||
            data['id'] is! String ||
            (data['id'] as String).isEmpty ||
            data['status'] != expectedStatus) {
          attempt._uncertain = true;
          throw const AttendanceClockException(
            'Hasil absensi belum pasti. Coba ulang pengiriman yang sama.',
          );
        }
        attempt._uncertain = true;
        await _storage.clearPendingAttendance(
          session.tenantId,
          session.employeeId,
        );
        attempt._started = false;
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (!attempt._uncertain &&
            status != null &&
            status >= 400 &&
            status < 500 &&
            status != 408 &&
            status != 429) {
          await _storage.clearPendingAttendance(
            session.tenantId,
            session.employeeId,
          );
          attempt._started = false;
          final body = error.response?.data;
          if (body is Map && body['code'] == 'OUTSIDE_GEOFENCE') {
            throw const AttendanceOutsideGeofenceException();
          }
          if (body is Map &&
              body['code'] == 'EARLY_DEPARTURE_REASON_REQUIRED') {
            throw const AttendanceEarlyDepartureException();
          }
          if (body is Map && body['code'] == 'CLOCK_IN_REASON_REQUIRED') {
            throw const AttendanceClockInReasonException();
          }
          throw AttendanceClockException(_rejectionMessage(error));
        }
        if (!attempt._uncertain && status == 429) {
          throw const AttendanceClockException(
            'Absensi belum diterima karena server sedang sibuk. Tunggu sebentar, lalu ulangi pengiriman yang sama.',
          );
        }
        attempt._uncertain = true;
        throw const AttendanceClockException(
          'Hasil absensi belum pasti. Coba ulang pengiriman yang sama; jangan membuat absensi baru.',
        );
      }
    } finally {
      _sending = false;
    }
  }

  String _rejectionMessage(DioException error) {
    final body = error.response?.data;
    final code = body is Map ? body['code'] : null;
    return switch (code) {
      'OUTSIDE_GEOFENCE' => 'Anda berada di luar area absensi yang diizinkan.',
      'AMBIGUOUS_ATTENDANCE_LOCATION' =>
        'Posisi Anda berada di lebih dari satu area absensi. Pindah ke titik '
            'yang hanya masuk satu area, lalu coba lagi.',
      'SHIFT_OVERLAP' => 'Jadwal ini bertumpukan dengan absensi lain.',
      'PREVIOUS_ATTENDANCE_UNVERIFIED' =>
        'Absen pulang sebelumnya tidak tercatat. Minta koreksi lebih dulu.',
      'GPS_ACCURACY_TOO_LOW' => 'Akurasi GPS tidak memenuhi kebijakan absensi.',
      'STALE_CAPTURE' => 'Lokasi sudah kedaluwarsa. Ambil ulang lokasi.',
      'OUTSIDE_WINDOW' => 'Batas absensi masuk untuk jadwal ini sudah lewat.',
      'NOT_SCHEDULED' => 'Tidak ada jadwal kerja yang berlaku.',
      'LOCATION_NOT_CONFIGURED' => 'Lokasi absensi belum dikonfigurasi.',
      'EMPLOYEE_NOT_ACTIVE' => 'Status karyawan tidak aktif.',
      'EMPLOYEE_NOT_LINKED' => 'Akun belum terhubung ke data karyawan.',
      'OCCURRENCE_ALREADY_EXISTS' =>
        'Absensi masuk untuk jadwal ini sudah tercatat di server.',
      'OPEN_OCCURRENCE_EXISTS' =>
        'Absensi masuk sudah tercatat dan belum diselesaikan di server.',
      'NOT_CLOCKED_IN' =>
        'Tidak ada absensi masuk yang masih terbuka di server.',
      'INVALID_SELFIE' => 'Selfie tidak sesuai dengan kebijakan absensi.',
      _ =>
        error.response?.statusCode == 401
            ? 'Sesi tidak valid. Masuk kembali.'
            : 'Absensi ditolak server. Periksa status dan coba lagi.',
    };
  }
}
