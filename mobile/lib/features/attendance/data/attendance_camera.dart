import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'attendance_clock_repository.dart';

class AttendanceSelfie {
  final Uint8List bytes;
  final String mimeSubtype;

  const AttendanceSelfie(this.bytes, this.mimeSubtype);
}

class AttendanceCamera {
  final ImagePicker _picker;

  AttendanceCamera({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  Future<void> cleanLostCapture() async {
    if (!Platform.isAndroid) return;
    final lost = await _picker.retrieveLostData();
    if (lost.exception != null) {
      throw const AttendanceClockException(
        'Foto kamera yang terputus tidak dapat dibersihkan. Coba lagi.',
      );
    }
    for (final file in lost.files ?? <XFile>[]) {
      await File(file.path).delete();
    }
  }

  Future<AttendanceSelfie?> capture() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const AttendanceClockException(
        'Selfie absensi hanya tersedia di Android dan iOS.',
      );
    }
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 1600,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    late final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } finally {
      await File(file.path).delete();
    }
    if (bytes.isEmpty || bytes.length > 5242880) {
      throw const AttendanceClockException(
        'Ukuran selfie tidak valid atau melebihi 5 MB.',
      );
    }
    final subtype = _imageSubtype(bytes);
    if (subtype == null) {
      throw const AttendanceClockException(
        'Format selfie harus JPEG, PNG, atau WebP.',
      );
    }
    return AttendanceSelfie(bytes, subtype);
  }

  String? _imageSubtype(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return 'jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0d &&
        bytes[5] == 0x0a &&
        bytes[6] == 0x1a &&
        bytes[7] == 0x0a) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'webp';
    }
    return null;
  }
}
