import 'package:flutter/foundation.dart';

import 'notification_repository.dart';

/// Notifikasi terbaru yang dipakai bersama oleh semua app bar.
class NotificationInbox extends ChangeNotifier {
  final NotificationRepository _repository;
  final String _tenantId;
  final void Function(AppNotification notification) onOpen;

  List<AppNotification>? items;
  bool failed = false;
  bool _loading = false;
  bool _disposed = false;

  NotificationInbox(this._repository, this._tenantId, {required this.onOpen});

  bool get hasUnread => items?.any((item) => !item.isRead) ?? false;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      items = await _repository.latest(_tenantId);
      failed = false;
    } catch (_) {
      failed = true;
    }
    _loading = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> open(AppNotification notification) async {
    onOpen(notification);
    if (notification.isRead) return;
    try {
      await _repository.markRead(_tenantId, notification.id);
    } catch (_) {
      // Tetap belum dibaca dan bisa dibuka lagi.
      return;
    }
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
