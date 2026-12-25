import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../data/employee_profile_repository.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/reveal.dart';

class EmployeePhoto extends StatefulWidget {
  final String tenantId;
  final String employeeId;
  final String name;
  final bool hasPhoto;
  final double radius;
  final EmployeeProfileRepository repository;

  const EmployeePhoto({
    super.key,
    required this.tenantId,
    required this.employeeId,
    required this.name,
    required this.hasPhoto,
    required this.radius,
    required this.repository,
  });

  @override
  State<EmployeePhoto> createState() => _EmployeePhotoState();
}

class _EmployeePhotoState extends State<EmployeePhoto> {
  Uint8List? _bytes;
  bool _loading = false;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    if (widget.hasPhoto) _load();
  }

  @override
  void didUpdateWidget(covariant EmployeePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenantId != widget.tenantId ||
        oldWidget.employeeId != widget.employeeId ||
        oldWidget.hasPhoto != widget.hasPhoto ||
        oldWidget.repository != widget.repository) {
      _requestId++;
      if (_bytes != null) MemoryImage(_bytes!).evict();
      _bytes = null;
      _loading = false;
      _error = null;
      if (widget.hasPhoto) _load();
    }
  }

  Future<void> _load() async {
    final request = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await widget.repository.photo(
        widget.tenantId,
        widget.employeeId,
      );
      if (mounted && request == _requestId) setState(() => _bytes = bytes);
    } on DioException {
      if (mounted && request == _requestId) {
        setState(() => _error = 'Foto gagal dimuat. Coba lagi.');
      }
    } on FormatException {
      if (mounted && request == _requestId) {
        setState(() => _error = 'Respons foto tidak valid. Coba lagi.');
      }
    } finally {
      if (mounted && request == _requestId) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _requestId++;
    if (_bytes != null) MemoryImage(_bytes!).evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: widget.radius,
    backgroundColor: AppColors.successBackground,
    child: _loading
        ? const CircularProgressIndicator(strokeWidth: 2)
        : _error != null
        ? IconButton(
            tooltip: _error,
            onPressed: _load,
            icon: const Icon(AppIcons.brokenImageOutlined),
          )
        : _bytes != null
        ? Reveal(
            offset: 0,
            child: ClipOval(
              child: Image.memory(
                _bytes!,
                width: widget.radius * 2,
                height: widget.radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Tooltip(
                  message: 'Foto tidak dapat ditampilkan.',
                  child: Icon(AppIcons.brokenImageOutlined),
                ),
              ),
            ),
          )
        : InitialAvatar(widget.name, radius: widget.radius),
  );
}
