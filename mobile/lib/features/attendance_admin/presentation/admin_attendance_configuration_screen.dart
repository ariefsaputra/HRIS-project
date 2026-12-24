import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../data/admin_attendance_configuration_repository.dart';
import 'attendance_setup_screen.dart';
import '../../employee/data/employee_list_repository.dart';
import '../../tenant/models/tenant_model.dart';

class AdminAttendanceConfigurationScreen extends StatefulWidget {
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final EmployeeListItem? employee;
  final AdminAttendanceConfigurationRepository? repository;

  const AdminAttendanceConfigurationScreen({
    super.key,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    this.employee,
    this.repository,
  });

  @override
  State<AdminAttendanceConfigurationScreen> createState() =>
      _AdminAttendanceConfigurationScreenState();
}

class _AdminAttendanceConfigurationScreenState
    extends State<AdminAttendanceConfigurationScreen> {
  AdminAttendanceConfiguration? _configuration;
  String? _errorMessage;
  String? _notice;
  String? _selectedLocationId;
  String? _selectedScheduleId;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  ({
    String locationId,
    String scheduleId,
    String? versionId,
    String? effectiveFrom,
    String? previousVersionId,
  })?
  _pendingSave;

  @override
  void initState() {
    super.initState();
    if (widget.employee == null) _loadConfiguration();
  }

  Future<bool> _loadConfiguration() async {
    final repository = widget.repository;
    if (repository == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Layanan konfigurasi absensi belum tersedia.';
      });
      return false;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final configuration = await repository.read(widget.tenant.id);
      if (!mounted) return false;
      final latest = configuration.upcoming ?? configuration.active;
      final pending = _pendingSave;
      final confirmed =
          pending != null &&
          (pending.versionId != null ||
              (latest?.id != pending.previousVersionId &&
                  latest?.location.id == pending.locationId &&
                  latest?.schedule.id == pending.scheduleId));
      setState(() {
        _configuration = configuration;
        _selectedLocationId =
            configuration.locations.any(
              (location) => location.id == _selectedLocationId,
            )
            ? _selectedLocationId
            : configuration.locations.any(
                (location) => location.id == latest?.location.id,
              )
            ? latest?.location.id
            : configuration.locations.firstOrNull?.id;
        _selectedScheduleId =
            configuration.schedules.any(
              (schedule) => schedule.id == _selectedScheduleId,
            )
            ? _selectedScheduleId
            : configuration.schedules.any(
                (schedule) => schedule.id == latest?.schedule.id,
              )
            ? latest?.schedule.id
            : configuration.schedules.firstOrNull?.id;
        if (confirmed) {
          _pendingSave = null;
          _isEditing = false;
          _notice = pending.versionId != null && latest?.id != pending.versionId
              ? 'Pengaturan kerja berhasil disimpan, berlaku ${pending.effectiveFrom}. Ringkasan menampilkan perubahan terdekat.'
              : 'Pengaturan kerja berhasil disimpan dan telah dimuat ulang.';
        } else if (pending != null) {
          _errorMessage =
              'Hasil penyimpanan belum pasti dan belum terlihat di server. Muat ulang kembali atau periksa dengan administrator sebelum mencoba lagi.';
        }
        _isLoading = false;
      });
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() {
        final message = _configurationError(error);
        _errorMessage = _pendingSave == null
            ? message
            : _pendingSave!.versionId == null
            ? 'Penyimpanan belum dapat dikonfirmasi. $message'
            : 'Pengaturan berhasil disimpan, tetapi data terbaru gagal dimuat. $message';
        _isLoading = false;
      });
      return false;
    }
  }

  Future<void> _saveConfiguration() async {
    final locationId = _selectedLocationId;
    final scheduleId = _selectedScheduleId;
    final configuration = _configuration;
    final repository = widget.repository;
    if (repository == null ||
        locationId == null ||
        scheduleId == null ||
        _pendingSave != null) {
      return;
    }

    final latest = configuration?.upcoming ?? configuration?.active;
    if (_latestVersionIsVisible(configuration) &&
        latest?.location.id == locationId &&
        latest?.schedule.id == scheduleId) {
      setState(() {
        _notice = 'Tidak ada perubahan untuk disimpan.';
        _isEditing = false;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _notice = null;
    });
    try {
      final version = await repository.create(
        tenantId: widget.tenant.id,
        workLocationId: locationId,
        workScheduleId: scheduleId,
      );
      if (!mounted) return;
      _pendingSave = (
        locationId: locationId,
        scheduleId: scheduleId,
        versionId: version.id,
        effectiveFrom: version.effectiveFrom,
        previousVersionId: latest?.id,
      );
      await _loadConfiguration();
      if (!mounted) return;
      setState(() => _isSaving = false);
    } catch (error) {
      if (!mounted) return;
      final message = _configurationError(error);
      final uncertain =
          error is FormatException ||
          (error is DioException &&
              (error.response == null ||
                  error.response?.statusCode == 408 ||
                  (error.response?.statusCode ?? 0) >= 500));
      if (uncertain) {
        _pendingSave = (
          locationId: locationId,
          scheduleId: scheduleId,
          versionId: null,
          effectiveFrom: null,
          previousVersionId: latest?.id,
        );
      }
      final reloaded = await _loadConfiguration();
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        if (!uncertain) {
          _errorMessage = reloaded
              ? message
              : '$message\nData terbaru juga gagal dimuat ulang.';
        }
      });
    }
  }

  bool _latestVersionIsVisible(AdminAttendanceConfiguration? configuration) {
    final upcoming = configuration?.upcoming;
    if (upcoming == null) return true;
    final upcomingDate = DateTime.tryParse(
      '${upcoming.effectiveFrom}T00:00:00Z',
    );
    final nextDate = DateTime.tryParse(
      '${configuration?.nextEffectiveFrom}T00:00:00Z',
    );
    return upcomingDate != null &&
        nextDate != null &&
        nextDate.difference(upcomingDate).inDays == 1;
  }

  Future<void> _openSetup(AttendanceSetupKind kind) async {
    final repository = widget.repository;
    final configuration = _configuration;
    if (repository == null || configuration == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AttendanceSetupScreen(
          kind: kind,
          tenantId: widget.tenant.id,
          repository: repository,
          locationsWithoutTimezone: configuration.locationsWithoutTimezone,
          shifts: configuration.shifts,
        ),
      ),
    );
    if (!mounted) return;
    await _loadConfiguration();
  }

  String _configurationError(Object error) {
    if (error is FormatException) return error.message;
    if (error is DioException) {
      if (error.response?.statusCode == 422) {
        final messages = _validationMessages(error.response?.data);
        if (messages.isNotEmpty) return messages.join('\n');
        return 'Data lokasi atau jadwal ditolak server. Muat ulang pilihan dan coba lagi.';
      }
      return switch (error.response?.statusCode) {
        401 => 'Sesi berakhir. Silakan masuk kembali.',
        403 => 'Anda tidak memiliki izin mengelola pengaturan absensi.',
        404 => 'Data pengaturan absensi tidak ditemukan.',
        _ => 'Pengaturan absensi gagal dimuat. Periksa koneksi lalu coba lagi.',
      };
    }
    return 'Pengaturan absensi gagal dimuat. Coba lagi.';
  }

  List<String> _validationMessages(Object? response) {
    if (response is! Map<String, dynamic> ||
        response['errors'] is! Map<String, dynamic>) {
      return const [];
    }

    final errors = response['errors'] as Map<String, dynamic>;
    const labels = {
      'work_location_id': 'Lokasi kerja',
      'work_schedule_id': 'Jadwal kerja',
    };
    return [
      for (final entry in errors.entries)
        if (entry.value is List)
          for (final message in entry.value as List)
            if (message is String)
              '${labels[entry.key] ?? 'Pengaturan'}: ${_localizedValidationMessage(message)}',
    ];
  }

  String _localizedValidationMessage(String message) => switch (message) {
    'The location must be active and have a geofence and attendance timezone.' =>
      'lokasi harus aktif, memiliki koordinat, radius geofence, dan zona waktu absensi.',
    'The location must have a valid attendance timezone.' =>
      'zona waktu absensi lokasi tidak valid.',
    'The schedule must be active in the current tenant.' =>
      'jadwal tidak aktif atau bukan milik perusahaan ini.',
    'The schedule must define all seven weekdays.' =>
      'jadwal harus mendefinisikan ketujuh hari.',
    'The schedule must use active shifts for all working days.' =>
      'setiap hari kerja harus menggunakan shift yang aktif.',
    _ => message,
  };

  @override
  Widget build(BuildContext context) {
    if (!widget.tenant.canAccessAdminDashboard) {
      return Scaffold(
        appBar: widget.appBar,
        body: const Center(
          child: Text('Anda tidak memiliki izin melihat pengaturan ini.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.employee == null)
                  const Text(
                    'Atur lokasi kerja utama dan jam kerja default perusahaan Anda.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  )
                else ...[
                  Text(
                    'Penugasan absensi',
                    style: const TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Atur jadwal dan lokasi khusus untuk karyawan ini.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _PreviewNotice(),
                ],
                if (widget.employee == null) ...[
                  const SizedBox(height: 12),
                  if (_errorMessage != null)
                    _ConfigurationMessage(
                      message: _errorMessage!,
                      isError: true,
                      onRetry: _loadConfiguration,
                    ),
                  if (_notice != null)
                    _ConfigurationMessage(message: _notice!, isError: false),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_configuration != null)
                    _CompanyConfiguration(
                      configuration: _configuration!,
                      isEditing: _isEditing,
                      isSaving: _isSaving,
                      saveBlocked: _pendingSave != null,
                      selectedLocationId: _selectedLocationId,
                      selectedScheduleId: _selectedScheduleId,
                      onLocationChanged: (value) =>
                          setState(() => _selectedLocationId = value),
                      onScheduleChanged: (value) =>
                          setState(() => _selectedScheduleId = value),
                      onEdit: () => setState(() {
                        _notice = null;
                        _isEditing = true;
                      }),
                      onCancel: () => setState(() {
                        _isEditing = false;
                        _notice = null;
                      }),
                      onSave: _saveConfiguration,
                      onSetup: _openSetup,
                    ),
                ] else
                  _EmployeeConfiguration(employee: widget.employee!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfigurationMessage extends StatelessWidget {
  final String message;
  final bool isError;
  final VoidCallback? onRetry;

  const _ConfigurationMessage({
    required this.message,
    required this.isError,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? AppColors.errorBackground
            : AppColors.successBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}

class _PreviewNotice extends StatelessWidget {
  const _PreviewNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.successBackground,
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(AppIcons.infoOutlineRounded, color: AppColors.primary, size: 18),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Pratinjau: pengaturan pada layar ini belum terhubung dan belum dapat disimpan.',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}

class _CompanyConfiguration extends StatelessWidget {
  final AdminAttendanceConfiguration configuration;
  final bool isEditing;
  final bool isSaving;
  final bool saveBlocked;
  final String? selectedLocationId;
  final String? selectedScheduleId;
  final ValueChanged<String?> onLocationChanged;
  final ValueChanged<String?> onScheduleChanged;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final ValueChanged<AttendanceSetupKind> onSetup;

  const _CompanyConfiguration({
    required this.configuration,
    required this.isEditing,
    required this.isSaving,
    required this.saveBlocked,
    required this.selectedLocationId,
    required this.selectedScheduleId,
    required this.onLocationChanged,
    required this.onScheduleChanged,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
    required this.onSetup,
  });

  @override
  Widget build(BuildContext context) {
    final current = configuration.upcoming ?? configuration.active;
    final locationOptions = configuration.locations;
    final scheduleOptions = configuration.schedules;
    final selectable = locationOptions.isNotEmpty && scheduleOptions.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsSection(
          icon: AppIcons.locationOnOutlined,
          title: 'Lokasi Kerja Utama',
          subtitle: 'Lokasi kantor utama untuk validasi absensi.',
          badge: current == null
              ? null
              : configuration.upcoming == null
              ? 'Aktif'
              : 'Akan datang',
          onEdit: isEditing ? null : onEdit,
          child: isEditing
              ? _ConfigurationDropdown(
                  label: 'Lokasi absensi',
                  value:
                      locationOptions.any(
                        (location) => location.id == selectedLocationId,
                      )
                      ? selectedLocationId
                      : null,
                  items: locationOptions
                      .map(
                        (location) => DropdownMenuItem(
                          value: location.id,
                          child: Text(
                            '${location.name} (${location.code})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: onLocationChanged,
                  emptyMessage:
                      'Tidak ada lokasi absensi yang memenuhi syarat.',
                )
              : current == null
              ? const _EmptyConfiguration(
                  text: 'Default lokasi absensi belum ditetapkan.',
                )
              : _LocationDetails(location: current.location),
        ),
        const SizedBox(height: 12),
        _SettingsSection(
          icon: AppIcons.calendarMonthOutlined,
          title: 'Jam Kerja Default',
          subtitle: 'Jadwal kerja reguler untuk fallback absensi.',
          onEdit: isEditing ? null : onEdit,
          child: isEditing
              ? _ConfigurationDropdown(
                  label: 'Jadwal kerja',
                  value:
                      scheduleOptions.any(
                        (schedule) => schedule.id == selectedScheduleId,
                      )
                      ? selectedScheduleId
                      : null,
                  items: scheduleOptions
                      .map(
                        (schedule) => DropdownMenuItem(
                          value: schedule.id,
                          child: Text(
                            '${schedule.name} (${schedule.code})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: onScheduleChanged,
                  emptyMessage: 'Tidak ada jadwal kerja yang memenuhi syarat.',
                )
              : current == null
              ? const _EmptyConfiguration(
                  text: 'Jadwal kerja default belum ditetapkan.',
                )
              : _WorkHoursDetails(
                  version: current,
                  shifts: configuration.shifts,
                ),
        ),
        if (configuration.active != null) ...[
          const SizedBox(height: 8),
          Text(
            'Berlaku sejak ${configuration.active!.effectiveFrom}.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
        if (configuration.upcoming != null) ...[
          const SizedBox(height: 8),
          Text(
            'Perubahan berikutnya berlaku ${configuration.upcoming!.effectiveFrom}.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
        if (isEditing) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton(
                onPressed: isSaving
                    ? null
                    : () => onSetup(AttendanceSetupKind.location),
                child: const Text('Tambah lokasi'),
              ),
              OutlinedButton(
                onPressed:
                    isSaving || configuration.locationsWithoutTimezone.isEmpty
                    ? null
                    : () => onSetup(AttendanceSetupKind.timezone),
                child: const Text('Atur zona waktu'),
              ),
              OutlinedButton(
                onPressed: isSaving
                    ? null
                    : () => onSetup(AttendanceSetupKind.shift),
                child: const Text('Tambah shift'),
              ),
              OutlinedButton(
                onPressed: isSaving
                    ? null
                    : () => onSetup(AttendanceSetupKind.schedule),
                child: const Text('Tambah jadwal'),
              ),
            ],
          ),
          if (!selectable) ...[
            const SizedBox(height: 12),
            const _EmptyConfiguration(
              text:
                  'Pastikan tersedia lokasi dengan geofence dan zona waktu, serta jadwal tujuh hari dengan shift aktif.',
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isSaving ? null : onCancel,
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: !selectable || isSaving || saveBlocked
                      ? null
                      : onSave,
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          current == null
                              ? 'Tetapkan pengaturan'
                              : 'Simpan perubahan',
                        ),
                ),
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onEdit,
            icon: const Icon(AppIcons.editOutlined),
            label: Text(
              current == null ? 'Atur pengaturan' : 'Ubah pengaturan',
            ),
          ),
        ],
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback? onEdit;
  final Widget child;

  const _SettingsSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onEdit,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.06),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.successBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successBackground,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            if (onEdit != null)
              IconButton(
                tooltip: 'Ubah $title',
                onPressed: onEdit,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(
                  AppIcons.editOutlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

class _EmptyConfiguration extends StatelessWidget {
  final String text;

  const _EmptyConfiguration({required this.text});

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
  );
}

class _ConfigurationDropdown extends StatelessWidget {
  final String label;
  final String? value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;
  final String emptyMessage;

  const _ConfigurationDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return _EmptyConfiguration(text: emptyMessage);
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: items,
      onChanged: onChanged,
    );
  }
}

class _LocationDetails extends StatelessWidget {
  final AttendanceConfigurationLocation location;

  const _LocationDetails({required this.location});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LocationLine(
          icon: AppIcons.businessOutlined,
          text: '${location.name} (${location.code})',
          emphasized: true,
        ),
        const SizedBox(height: 5),
        _LocationLine(
          icon: AppIcons.locationOnOutlined,
          text: location.address?.isNotEmpty == true
              ? location.address!
              : 'Alamat belum tersedia',
        ),
        const SizedBox(height: 3),
        _LocationLine(
          icon: AppIcons.public,
          text: 'Zona waktu: ${location.timezone}',
        ),
        const SizedBox(height: 3),
        _LocationLine(
          icon: AppIcons.gpsFixed,
          text: 'Radius geofence: ${location.geofenceRadiusMeters} meter',
        ),
      ],
    ),
  );
}

class _LocationLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool emphasized;

  const _LocationLine({
    required this.icon,
    required this.text,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: 13,
        color: emphasized ? AppColors.textPrimary : AppColors.textSecondary,
      ),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            color: emphasized ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: emphasized ? 12 : 11,
            fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
            height: 1.35,
          ),
        ),
      ),
    ],
  );
}

class _WorkHoursDetails extends StatelessWidget {
  final AttendanceDefaultVersion version;
  final List<AttendanceConfigurationShift> shifts;

  const _WorkHoursDetails({required this.version, required this.shifts});

  @override
  Widget build(BuildContext context) {
    const weekdays = [
      '',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    final workingDays = version.schedule.days
        .where((day) => day.isWorkingDay)
        .map((day) => weekdays[day.dayOfWeek])
        .join(', ');
    final shiftIds = version.schedule.days
        .where((day) => day.isWorkingDay)
        .map((day) => day.shiftId)
        .whereType<String>()
        .toSet();
    final assignedShifts = shifts
        .where((shift) => shiftIds.contains(shift.id))
        .toList(growable: false);
    String times(bool start) => assignedShifts
        .map((shift) => start ? shift.startTime : shift.endTime)
        .whereType<String>()
        .toSet()
        .join(', ');
    String tolerances(int Function(AttendanceConfigurationShift) value) =>
        assignedShifts
            .map(value)
            .toSet()
            .map((minutes) => '$minutes menit')
            .join(', ');
    return Column(
      children: [
        _WorkHourRow(
          icon: AppIcons.layersOutlined,
          label: 'Jadwal',
          value: version.schedule.name,
        ),
        _WorkHourRow(
          icon: AppIcons.loginRounded,
          label: 'Jam masuk',
          value: times(true).isEmpty ? 'Fleksibel' : times(true),
        ),
        _WorkHourRow(
          icon: AppIcons.logoutRounded,
          label: 'Jam pulang',
          value: times(false).isEmpty ? 'Fleksibel' : times(false),
        ),
        _WorkHourRow(
          icon: AppIcons.scheduleOutlined,
          label: 'Toleransi keterlambatan',
          value: tolerances((shift) => shift.lateGraceMinutes),
        ),
        _WorkHourRow(
          icon: AppIcons.hourglassBottomRounded,
          label: 'Toleransi pulang lebih awal',
          value: tolerances((shift) => shift.earlyDepartureGraceMinutes),
        ),
        _WorkHourRow(
          icon: AppIcons.calendarMonthOutlined,
          label: 'Hari kerja',
          value: workingDays.isEmpty ? 'Tidak ada' : workingDays,
          isLast: true,
        ),
      ],
    );
  }
}

class _WorkHourRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  const _WorkHourRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: isLast ? 0 : 7),
    child: Row(
      children: [
        Icon(icon, color: AppColors.textSecondary, size: 13),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _EmployeeConfiguration extends StatelessWidget {
  final EmployeeListItem employee;

  const _EmployeeConfiguration({required this.employee});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ConfigurationCard(
        icon: AppIcons.personOutlineRounded,
        title: 'Karyawan',
        subtitle: 'Karyawan yang dipilih dari daftar.',
        children: [
          Text(
            employee.name,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            employee.number,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          const _Field(label: 'Berlaku mulai', value: 'Belum dapat dipilih'),
        ],
      ),
      const SizedBox(height: 16),
      const _ConfigurationCard(
        icon: AppIcons.calendarMonthOutlined,
        title: 'Jadwal khusus',
        subtitle: 'Jadwal ini hanya berlaku untuk karyawan yang dipilih.',
        children: [
          _Field(label: 'Hari kerja', value: 'Belum dapat dipilih'),
          _Field(label: 'Jam masuk', value: 'Belum dapat dipilih'),
          _Field(label: 'Jam keluar', value: 'Belum dapat dipilih'),
          OutlinedButton(onPressed: null, child: Text('Tambah jadwal')),
        ],
      ),
      const SizedBox(height: 16),
      const _ConfigurationCard(
        icon: AppIcons.locationOnOutlined,
        title: 'Lokasi khusus',
        subtitle: 'Jam kerja mengikuti zona waktu lokasi karyawan.',
        children: [
          _Field(label: 'Lokasi absensi', value: 'Belum dapat dipilih'),
          _Field(label: 'Zona waktu lokasi', value: 'Belum tersedia'),
          OutlinedButton(onPressed: null, child: Text('Tambah lokasi')),
        ],
      ),
      const SizedBox(height: 16),
      const Text(
        'Penugasan khusus tidak mengubah jadwal atau lokasi karyawan lain.',
        style: TextStyle(color: AppColors.textSecondary, height: 1.4),
      ),
      const SizedBox(height: 16),
      const FilledButton(onPressed: null, child: Text('Simpan penugasan')),
    ],
  );
}

class _ConfigurationCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _ConfigurationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}

class _Field extends StatelessWidget {
  final String label;
  final String value;

  const _Field({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      enabled: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: value,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
