import 'package:dio/dio.dart';

import '../../dashboard/data/employee_dashboard_repository.dart';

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
      'not_scheduled' => 'Tidak ada jadwal kerja',
      'outside_window' => 'Di luar waktu absensi masuk',
      'already_clocked_in' => 'Sudah absensi masuk',
      'completed' => 'Absensi selesai',
      'location_not_configured' => 'Lokasi absensi belum dikonfigurasi',
      'not_eligible' => 'Tidak memenuhi syarat absensi',
      null when today.occurrenceStatus == 'clocked_in' => 'Sudah absensi masuk',
      null when today.occurrenceStatus == 'completed' => 'Absensi selesai',
      null when today.canClockIn => 'Absensi masuk tersedia',
      null when today.canClockOut => 'Absensi pulang tersedia',
      _ => 'Status absensi belum dapat ditampilkan',
    };
