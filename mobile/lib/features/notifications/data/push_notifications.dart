import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_storage.dart';
import '../../auth/providers/auth_providers.dart';
import 'notification_repository.dart';

final pushNotificationsProvider = Provider<PushNotifications>(
  (ref) => PushNotifications(
    ref.watch(apiClientProvider).dio,
    ref.watch(secureStorageProvider),
    const FirebasePushMessaging(),
  ),
);

class PushMessage {
  final String id;
  final String tenantId;
  final String eventType;
  final String? subjectId;
  final String title;
  final String body;

  const PushMessage({
    required this.id,
    required this.tenantId,
    required this.eventType,
    this.subjectId,
    this.title = '',
    this.body = '',
  });

  /// Kosong bila pesan bukan kiriman server HRIS.
  static PushMessage? parse(RemoteMessage message) {
    final data = message.data;
    final id = data['notification_id'];
    final tenantId = data['tenant_id'];
    final eventType = data['event_type'];
    if (id is! String || tenantId is! String || eventType is! String) {
      return null;
    }
    return PushMessage(
      id: id,
      tenantId: tenantId,
      eventType: eventType,
      subjectId: data['subject_id'] as String?,
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
    );
  }

  AppNotification get notification => AppNotification(
    id: id,
    eventType: eventType,
    subjectId: subjectId,
    details: const {},
    createdAt: DateTime.now(),
    isRead: false,
  );
}

abstract interface class PushMessaging {
  /// Salah bila perangkat atau build ini tidak mendukung push.
  Future<bool> initialize();
  Future<void> requestPermission();

  /// Meminta id ponsel ini, yang datang lewat [registrations].
  Future<void> register();

  /// Pesan yang ditekan saat aplikasi masih tertutup.
  Future<PushMessage?> initialMessage();
  Stream<String> get registrations;
  Stream<PushMessage> get opened;
  Stream<PushMessage> get received;
}

class FirebasePushMessaging implements PushMessaging {
  const FirebasePushMessaging();

  @override
  Future<bool> initialize() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      await Firebase.initializeApp();
      return true;
    } catch (error) {
      // Build tanpa google-services.json tetap bisa dipakai.
      debugPrint('PUSH UNAVAILABLE: ${error.runtimeType}');
      return false;
    }
  }

  @override
  Future<void> requestPermission() =>
      FirebaseMessaging.instance.requestPermission();

  @override
  Future<void> register() => FirebaseMessaging.instance.register();

  @override
  Future<PushMessage?> initialMessage() async {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    return message == null ? null : PushMessage.parse(message);
  }

  @override
  Stream<String> get registrations => FirebaseMessaging.instance.onRegistered;

  @override
  Stream<PushMessage> get opened =>
      _parse(FirebaseMessaging.onMessageOpenedApp);

  @override
  Stream<PushMessage> get received => _parse(FirebaseMessaging.onMessage);

  static Stream<PushMessage> _parse(Stream<RemoteMessage> messages) =>
      messages.map(PushMessage.parse).where((item) => item != null).cast();
}

/// Mendaftarkan ponsel ini ke server dan meneruskan pesan yang masuk.
///
/// Server menghapus pendaftaran saat karyawan keluar.
class PushNotifications {
  final Dio _dio;
  final SecureStorage _storage;
  final PushMessaging _messaging;
  final _subscriptions = <StreamSubscription<Object?>>[];
  bool _active = false;
  String? _fid;
  bool _registered = false;

  PushNotifications(this._dio, this._storage, this._messaging);

  /// Selesai setelah karyawan menjawab dialog izin.
  Future<void> start({
    required void Function(PushMessage message) onOpened,
    required void Function(PushMessage message) onReceived,
  }) async {
    // Sesi tanpa "Ingat saya" berakhir saat aplikasi ditutup, jadi ponselnya
    // tidak boleh terus menerima pesan.
    if (_storage.isTemporarySession) return;
    try {
      if (!await _messaging.initialize()) return;
      _active = true;
      _registered = false;
      _subscriptions
        ..add(_messaging.opened.listen(onOpened))
        ..add(_messaging.received.listen(onReceived))
        ..add(_messaging.registrations.listen(_send));
      final initial = await _messaging.initialMessage();
      if (initial != null) onOpened(initial);
      await _messaging.requestPermission();
    } catch (error) {
      debugPrint('PUSH START ERROR: ${error.runtimeType}');
    }
    // Tetap didaftarkan bila izin ditolak, karena bisa diaktifkan di pengaturan.
    unawaited(register());
  }

  /// Dicoba lagi setiap aplikasi dibuka sampai server menerimanya.
  Future<void> register() async {
    if (!_active || _registered) return;
    try {
      if (_fid case final fid?) {
        await _send(fid);
      } else {
        await _messaging.register();
      }
    } catch (error) {
      debugPrint('PUSH ID ERROR: ${error.runtimeType}');
    }
  }

  Future<void> _send(String fid) async {
    if (!_active) return;
    _fid = fid;
    _registered = false;
    try {
      await _dio.put<Object?>('/me/push-device', data: {'fid': fid});
      _registered = true;
    } catch (error) {
      debugPrint('PUSH REGISTER ERROR: ${error.runtimeType}');
    }
  }

  void stop() {
    _active = false;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }
}
