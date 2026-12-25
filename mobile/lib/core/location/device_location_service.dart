import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

class LocationPickerException implements Exception {
  final String message;

  const LocationPickerException(this.message);
}

class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}

class DeviceLocation {
  final GeoPoint point;
  final double? accuracy;
  final DateTime? capturedAt;
  final bool? isMocked;

  const DeviceLocation(
    this.point,
    this.accuracy, {
    this.capturedAt,
    this.isMocked,
  });
}

class DeviceLocationService {
  Future<DeviceLocation> currentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationPickerException(
          'Layanan lokasi perangkat nonaktif. Aktifkan GPS lalu coba lagi.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const LocationPickerException(
          'Izin lokasi ditolak. Izinkan akses lokasi untuk menggunakan GPS.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationPickerException(
          'Izin lokasi ditolak permanen. Aktifkan izin lokasi di pengaturan perangkat.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!validCoordinates(position.latitude, position.longitude) ||
          (position.hasAccuracy &&
              (!position.accuracy.isFinite || position.accuracy < 0))) {
        throw const LocationPickerException(
          'Perangkat memberikan lokasi atau akurasi yang tidak valid.',
        );
      }
      return DeviceLocation(
        GeoPoint(position.latitude, position.longitude),
        position.hasAccuracy ? position.accuracy : null,
        capturedAt: position.timestamp,
        isMocked: position.isMocked,
      );
    } on LocationServiceDisabledException {
      throw const LocationPickerException(
        'Layanan lokasi perangkat nonaktif. Aktifkan GPS lalu coba lagi.',
      );
    } on PermissionDeniedException {
      throw const LocationPickerException('Izin lokasi ditolak.');
    } on PermissionDefinitionsNotFoundException {
      throw const LocationPickerException(
        'Izin lokasi belum dikonfigurasi untuk aplikasi ini.',
      );
    } on PermissionRequestInProgressException {
      throw const LocationPickerException(
        'Permintaan izin lokasi sedang berlangsung. Coba lagi.',
      );
    } on ActivityMissingException {
      throw const LocationPickerException(
        'Lokasi tidak dapat diakses dari layar ini.',
      );
    } on PositionUpdateException {
      throw const LocationPickerException(
        'Lokasi perangkat tidak tersedia. Periksa GPS dan coba lagi.',
      );
    } on TimeoutException {
      throw const LocationPickerException(
        'GPS belum mendapatkan lokasi. Coba lagi di area terbuka.',
      );
    } on PlatformException {
      throw const LocationPickerException(
        'Lokasi perangkat tidak tersedia. Periksa GPS dan coba lagi.',
      );
    } on UnsupportedError {
      throw const LocationPickerException(
        'GPS tidak didukung pada perangkat ini.',
      );
    }
  }
}

bool validCoordinates(double latitude, double longitude) =>
    latitude.isFinite &&
    longitude.isFinite &&
    latitude >= -90 &&
    latitude <= 90 &&
    longitude >= -180 &&
    longitude <= 180;

/// Jarak lingkaran besar, dengan jari-jari bumi yang sama seperti di server.
double distanceMeters(GeoPoint a, GeoPoint b) {
  double radians(double degrees) => degrees * pi / 180;
  final latitudeDelta = radians(b.latitude - a.latitude);
  final longitudeDelta = radians(b.longitude - a.longitude);
  final haversine =
      pow(sin(latitudeDelta / 2), 2) +
      cos(radians(a.latitude)) *
          cos(radians(b.latitude)) *
          pow(sin(longitudeDelta / 2), 2);
  return 2 * 6371008.8 * asin(min(1.0, sqrt(haversine)));
}
