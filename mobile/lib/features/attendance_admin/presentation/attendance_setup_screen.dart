import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../data/location_picker_services.dart';
import '../data/admin_attendance_configuration_repository.dart';
import 'work_location_picker_screen.dart';

enum AttendanceSetupKind { location, timezone, shift, schedule }

class AttendanceSetupScreen extends StatefulWidget {
  final AttendanceSetupKind kind;
  final String tenantId;
  final AdminAttendanceConfigurationRepository repository;
  final List<AttendanceConfigurationLocation> locationsWithoutTimezone;
  final List<AttendanceConfigurationShift> shifts;

  const AttendanceSetupScreen({
    super.key,
    required this.kind,
    required this.tenantId,
    required this.repository,
    required this.locationsWithoutTimezone,
    required this.shifts,
  });

  @override
  State<AttendanceSetupScreen> createState() => _AttendanceSetupScreenState();
}

class _AttendanceSetupScreenState extends State<AttendanceSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _radius = TextEditingController();
  final _timezone = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _late = TextEditingController();
  final _early = TextEditingController();
  final _workingDays = <int>{};
  String? _locationId;
  String? _shiftId;
  String? _error;
  bool _nextDay = false;
  bool _busy = false;
  bool _uncertain = false;

  @override
  void dispose() {
    for (final controller in [
      _code,
      _name,
      _address,
      _latitude,
      _longitude,
      _radius,
      _timezone,
      _start,
      _end,
      _late,
      _early,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi.' : null;

  String? _codeValidator(String? value) {
    final required = _required(value);
    if (required != null) return required;
    return RegExp(r'^[A-Za-z0-9._/-]{1,50}$').hasMatch(value!.trim())
        ? null
        : 'Gunakan huruf, angka, titik, garis bawah, garis miring atau tanda hubung (maks. 50).';
  }

  String? _number(
    String? value,
    double min,
    double max, {
    bool integer = false,
  }) {
    final number = integer
        ? int.tryParse(value ?? '')
        : double.tryParse(value ?? '');
    if (number == null || !number.isFinite || number < min || number > max) {
      return 'Masukkan ${integer ? 'bilangan bulat' : 'angka'} antara $min dan $max.';
    }
    return null;
  }

  String? _time(String? value) =>
      RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value ?? '')
      ? null
      : 'Gunakan format 24 jam, misalnya 08:00.';

  Future<void> _openPicker() async {
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    final initialPoint =
        latitude != null &&
            longitude != null &&
            validCoordinates(latitude, longitude)
        ? GeoPoint(latitude, longitude)
        : null;
    final selected = await Navigator.of(context).push<SelectedWorkLocation>(
      MaterialPageRoute(
        builder: (_) => WorkLocationPickerScreen(initialPoint: initialPoint),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _latitude.text = selected.point.latitude.toStringAsFixed(7);
      _longitude.text = selected.point.longitude.toStringAsFixed(7);
      if (selected.address != null) _address.text = selected.address!;
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      switch (widget.kind) {
        case AttendanceSetupKind.location:
          await widget.repository.createLocation(
            tenantId: widget.tenantId,
            code: _code.text.trim(),
            name: _name.text.trim(),
            address: _address.text.trim(),
            latitude: double.parse(_latitude.text.trim()),
            longitude: double.parse(_longitude.text.trim()),
            radius: int.parse(_radius.text.trim()),
          );
        case AttendanceSetupKind.timezone:
          await widget.repository.saveLocationTimezone(
            tenantId: widget.tenantId,
            locationId: _locationId!,
            timezone: _timezone.text.trim(),
          );
        case AttendanceSetupKind.shift:
          await widget.repository.createFixedShift(
            tenantId: widget.tenantId,
            code: _code.text.trim(),
            name: _name.text.trim(),
            startTime: _start.text.trim(),
            endTime: _end.text.trim(),
            endsNextDay: _nextDay,
            lateGraceMinutes: int.parse(_late.text.trim()),
            earlyDepartureGraceMinutes: int.parse(_early.text.trim()),
          );
        case AttendanceSetupKind.schedule:
          await widget.repository.createSchedule(
            tenantId: widget.tenantId,
            code: _code.text.trim(),
            name: _name.text.trim(),
            shiftId: _shiftId,
            workingDays: _workingDays,
          );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (error) {
      if (!mounted) return;
      final status = error.response?.statusCode;
      final uncertain = status == null || status == 408 || status >= 500;
      setState(() {
        _busy = false;
        _uncertain = uncertain;
        _error = uncertain
            ? 'Hasil penyimpanan belum pasti. Kembali dan muat ulang data sebelum mencoba lagi agar tidak membuat duplikat.'
            : _serverError(error);
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _uncertain = true;
        _error =
            'Respons penyimpanan tidak valid. Kembali dan muat ulang data sebelum mencoba lagi.';
      });
    }
  }

  String _serverError(DioException error) {
    if (error.response?.statusCode == 403) {
      return 'Anda tidak memiliki izin mengubah pengaturan ini.';
    }
    final data = error.response?.data;
    if (data is Map<String, dynamic> &&
        data['errors'] is Map<String, dynamic>) {
      final errors = data['errors'] as Map<String, dynamic>;
      final messages = <String>[];
      for (final entry in errors.entries) {
        if (entry.value is List) {
          for (final message in entry.value as List) {
            if (message is String) messages.add('${entry.key}: $message');
          }
        }
      }
      if (messages.isNotEmpty) return messages.join('\n');
    }
    return 'Penyimpanan ditolak server (${error.response?.statusCode}).';
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator ?? _required,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.kind) {
      AttendanceSetupKind.location => 'Tambah lokasi kerja',
      AttendanceSetupKind.timezone => 'Atur zona waktu lokasi',
      AttendanceSetupKind.shift => 'Tambah shift tetap',
      AttendanceSetupKind.schedule => 'Tambah jadwal kerja',
    };
    const weekdays = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.kind != AttendanceSetupKind.timezone) ...[
                    _field('Kode', _code, validator: _codeValidator),
                    _field('Nama', _name),
                  ],
                  if (widget.kind == AttendanceSetupKind.location) ...[
                    _field(
                      'Alamat (opsional)',
                      _address,
                      validator: (_) => null,
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy || _uncertain ? null : _openPicker,
                      icon: const Icon(AppIcons.gpsFixed),
                      label: const Text('Pilih lokasi di peta atau GPS'),
                    ),
                    const Text(
                      'Area peta dan pencarian tempat dikirim ke Overpass. Periksa alamat dan titik lokasi sebelum menyimpan.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    _field(
                      'Latitude',
                      _latitude,
                      validator: (v) => _number(v, -90, 90),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                    _field(
                      'Longitude',
                      _longitude,
                      validator: (v) => _number(v, -180, 180),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                    _field(
                      'Radius geofence (meter)',
                      _radius,
                      validator: (v) => _number(v, 1, 100000, integer: true),
                      keyboardType: TextInputType.number,
                    ),
                    const Text(
                      'Setelah lokasi dibuat, atur zona waktu absensi sebelum memilihnya sebagai default.',
                    ),
                  ],
                  if (widget.kind == AttendanceSetupKind.timezone) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _locationId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Lokasi',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final location in widget.locationsWithoutTimezone)
                          DropdownMenuItem(
                            value: location.id,
                            child: Text(
                              '${location.name} (${location.code})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _locationId = value),
                      validator: _required,
                    ),
                    const SizedBox(height: 12),
                    _field('Zona waktu IANA (contoh: Asia/Jakarta)', _timezone),
                  ],
                  if (widget.kind == AttendanceSetupKind.shift) ...[
                    _field(
                      'Jam masuk (HH:mm)',
                      _start,
                      validator: _time,
                      keyboardType: TextInputType.datetime,
                    ),
                    _field(
                      'Jam pulang (HH:mm)',
                      _end,
                      validator: _time,
                      keyboardType: TextInputType.datetime,
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _nextDay,
                      onChanged: (value) =>
                          setState(() => _nextDay = value ?? false),
                      title: const Text('Pulang pada hari berikutnya'),
                    ),
                    _field(
                      'Toleransi terlambat (menit)',
                      _late,
                      validator: (v) => _number(v, 0, 240, integer: true),
                      keyboardType: TextInputType.number,
                    ),
                    _field(
                      'Toleransi pulang awal (menit)',
                      _early,
                      validator: (v) => _number(v, 0, 240, integer: true),
                      keyboardType: TextInputType.number,
                    ),
                    const Text(
                      'Shift yang dibuat di sini tidak memiliki jeda istirahat.',
                    ),
                  ],
                  if (widget.kind == AttendanceSetupKind.schedule) ...[
                    DropdownButtonFormField<String>(
                      initialValue: _shiftId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Shift untuk hari kerja',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final shift in widget.shifts)
                          DropdownMenuItem(
                            value: shift.id,
                            child: Text(
                              shift.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _shiftId = value),
                      validator: (value) =>
                          _workingDays.isEmpty ? null : _required(value),
                    ),
                    const SizedBox(height: 12),
                    const Text('Pilih hari kerja:'),
                    for (var index = 0; index < weekdays.length; index++)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(weekdays[index]),
                        value: _workingDays.contains(index + 1),
                        onChanged: (value) => setState(() {
                          if (value == true) {
                            _workingDays.add(index + 1);
                          } else {
                            _workingDays.remove(index + 1);
                          }
                        }),
                      ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy || _uncertain ? null : _submit,
                    child: Text(_busy ? 'Menyimpan...' : 'Simpan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
