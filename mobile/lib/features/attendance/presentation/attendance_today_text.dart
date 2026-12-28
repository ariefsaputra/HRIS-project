import 'package:dio/dio.dart';

import '../../dashboard/data/employee_dashboard_repository.dart';
import '../../../core/widgets/app_badge.dart';

String attendanceTodayError(Object? error) {
  if (error is DioException) {
    if (error.response?.statusCode == 403) {
      return 'Anda tidak memiliki akses ke status absensi.';
    }
    if (error.response?.statusCode == 401) {
      return 'Sesi tidak valid. Silakan masuk kembali.';
    }
    final data = error.response?.data;
    if (error.response?.statusCode == 404 &&
        data is Map &&
        data['code'] == 'EMPLOYEE_NOT_LINKED') {
      return 'Akun belum terhubung ke data karyawan.';
    }
  }
  return 'Tidak dapat memuat status absensi.';
}

String attendanceTodayStatus(EmployeeAttendanceToday today) =>
    switch (today.reason) {
      _ when today.occurrenceStatus == 'missing_clock_out' =>
        'Absen pulang tidak tercatat. Hubungi administrator untuk koreksi',
      'not_scheduled' => 'Tidak ada jadwal kerja',
      'outside_window' =>
        today.clockInClosesAt == null
            ? 'Di luar waktu absensi masuk'
            : 'Batas absensi masuk hari ini sudah lewat',
      'already_clocked_in' => 'Sudah absensi masuk',
      'completed' => 'Absensi selesai',
      'location_not_configured' => 'Lokasi absensi belum dikonfigurasi',
      'not_eligible' => _notEligible(today.reasonDetail),
      null when today.occurrenceStatus == 'clocked_in' => 'Sudah absensi masuk',
      null when today.occurrenceStatus == 'completed' => 'Absensi selesai',
      null when today.canClockIn => 'Absensi masuk tersedia',
      null when today.canClockOut => 'Absensi pulang tersedia',
      _ => 'Status absensi belum dapat ditampilkan',
    };

String _notEligible(String? detail) => switch (detail) {
  'missing_clock_out' =>
    'Batas absen pulang sudah lewat. Hubungi administrator untuk koreksi',
  'hr_assignment_not_found' =>
    'Penempatan kerja Anda belum aktif atau lokasi kerjanya belum siap. Hubungi HR',
  'ambiguous_hr_assignment' || 'ambiguous_schedule_assignment' =>
    'Data penempatan atau jadwal Anda ganda. Hubungi HR',
  'default_configuration_not_found' =>
    'Lokasi absensi perusahaan belum aktif. Hubungi HR',
  'employee_link_not_effective' =>
    'Akun Anda belum berlaku untuk absensi pada tanggal ini. Hubungi HR',
  'employee_not_joined' => 'Tanggal mulai kerja Anda belum tiba',
  'employee_not_active' => 'Status karyawan Anda tidak aktif. Hubungi HR',
  'schedule_inactive' => 'Jadwal kerja Anda tidak aktif. Hubungi HR',
  'shift_overlap' => 'Jadwal ini bertumpukan dengan absensi lain. Hubungi HR',
  'previous_attendance_unverified' =>
    'Absen pulang sebelumnya tidak tercatat. Minta koreksi lebih dulu',
  'shift_configuration_invalid' => 'Jam shift belum lengkap. Hubungi HR',
  _ => 'Tidak memenuhi syarat absensi. Hubungi HR',
};

/// Jam perangkat, misalnya 08.00.
String attendanceClockTime(DateTime time) {
  final local = time.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(local.hour)}.${twoDigits(local.minute)}';
}

String attendanceRecordStatus(String status) => switch (status) {
  'scheduled' => 'Terjadwal',
  'clocked_in' => 'Sudah masuk',
  'completed' => 'Selesai',
  'absent' => 'Tidak hadir',
  'missing_clock_out' => 'Absen pulang tidak tercatat',
  _ => 'Status tidak dikenal',
};

BadgeTone attendanceRecordTone(String status) => switch (status) {
  'clocked_in' || 'completed' => BadgeTone.positive,
  'missing_clock_out' => BadgeTone.waiting,
  'absent' => BadgeTone.negative,
  _ => BadgeTone.neutral,
};
