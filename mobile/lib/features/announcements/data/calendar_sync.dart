import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'announcement_repository.dart';

enum CalendarStatus { synced, denied, noAccount }

/// Memasukkan acara dari pengumuman ke Google Calendar di ponsel Android
/// setiap kali aplikasi dibuka, dan menghapus acara yang dibatalkan.
class CalendarSync extends ChangeNotifier {
  static const _channel = MethodChannel('orvanta/calendar');

  final AnnouncementRepository _repository;
  final String _tenantId;
  final String _email;

  /// Kosong bila belum diketahui atau perangkat tidak didukung.
  CalendarStatus? status;

  /// Akun Google yang menerima acara.
  String? account;

  bool _running = false;
  bool _disposed = false;

  CalendarSync(this._repository, this._tenantId, this._email);

  /// [ask] berarti karyawan sendiri yang menekan tombol izin. Tanpa itu, izin
  /// hanya diminta sekali, saat ada acara pertama.
  Future<void> sync({bool ask = false}) async {
    if (_running || defaultTargetPlatform != TargetPlatform.android) return;
    _running = true;
    try {
      final events = await _repository.upcoming(_tenantId);
      if (_disposed) return;
      final result = await _channel.invokeMapMethod<String, Object?>('sync', {
        'email': _email,
        'ask': ask,
        'events': [for (final event in events) _event(event, event.startsAt!)],
      });
      status = switch (result?['status']) {
        'synced' => CalendarStatus.synced,
        'denied' => CalendarStatus.denied,
        'no_account' => CalendarStatus.noAccount,
        _ => null,
      };
      account = result?['account'] as String?;
    } catch (_) {
      // Dicoba lagi saat aplikasi dibuka berikutnya.
    } finally {
      _running = false;
    }
    if (!_disposed) notifyListeners();
  }

  static Map<String, Object?> _event(Announcement item, DateTime start) => {
    'id': item.id,
    'title': item.title,
    'body': item.body,
    'location': item.location,
    'start': start.millisecondsSinceEpoch,
    // Kalender mewajibkan waktu selesai.
    'end': (item.endsAt ?? start.add(const Duration(hours: 1)))
        .millisecondsSinceEpoch,
    'remind': item.remindAt?.millisecondsSinceEpoch,
    'timezone': item.timezone,
    'cancelled': item.isCancelled,
  };

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
