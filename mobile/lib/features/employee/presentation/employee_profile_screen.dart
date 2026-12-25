import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/network/private_file_link.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_list_repository.dart';
import '../data/employee_profile_repository.dart';
import 'employee_additional_locations.dart';
import 'employee_edit_screen.dart';
import 'employee_photo.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/brand_swoosh.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

enum _ProfileSection {
  overview,
  location,
  shift,
  others,
  assignments,
  contracts,
  documents,
}

class EmployeeProfileScreen extends StatefulWidget {
  final TenantModel tenant;
  final String employeeId;
  final EmployeeProfileRepository repository;
  final OpenLink? openLink;
  final Future<bool> Function(EmployeeListItem)? onAssignSchedule;
  final Future<bool> Function(Uri)? launchUri;
  final VoidCallback? onProfileUpdated;

  const EmployeeProfileScreen({
    super.key,
    required this.tenant,
    required this.employeeId,
    required this.repository,
    this.openLink,
    this.onAssignSchedule,
    this.launchUri,
    this.onProfileUpdated,
  });

  @override
  State<EmployeeProfileScreen> createState() => _EmployeeProfileScreenState();
}

class _EmployeeProfileScreenState extends State<EmployeeProfileScreen> {
  EmployeeProfile? _profile;
  AssignmentDisplay? _current;
  List<AssignmentDisplay>? _history;
  String? _error;
  String? _historyError;
  bool _loading = true;
  bool _historyLoading = false;
  _ProfileSection _section = _ProfileSection.location;
  EmployeeWorkLocation? _location;
  String? _locationError;
  bool _locationLoading = false;
  EmployeeSchedulePage? _schedules;
  String? _scheduleError;
  bool _scheduleLoading = false;
  int _schedulePage = 1;
  int _locationRequestId = 0;
  int _scheduleRequestId = 0;
  List<EmployeeContract>? _contracts;
  List<EmployeeDocument>? _documents;
  String? _openingDocumentId;
  String? _recordsError;
  bool _recordsLoading = false;
  int _requestId = 0;
  int _historyRequestId = 0;
  int _recordsRequestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant EmployeeProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.employeeId != widget.employeeId ||
        oldWidget.repository != widget.repository) {
      _historyRequestId++;
      _recordsRequestId++;
      _scheduleRequestId++;
      _history = null;
      _historyError = null;
      _historyLoading = false;
      _section = _ProfileSection.location;
      _schedules = null;
      _scheduleError = null;
      _scheduleLoading = false;
      _schedulePage = 1;
      _contracts = null;
      _documents = null;
      _recordsError = null;
      _recordsLoading = false;
      _load();
    }
  }

  @override
  void dispose() {
    _requestId++;
    _historyRequestId++;
    _recordsRequestId++;
    _locationRequestId++;
    _scheduleRequestId++;
    super.dispose();
  }

  String _message(Object error) {
    if (error is FormatException) return 'Respons data karyawan tidak valid.';
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
        403 => 'Anda tidak memiliki izin melihat data ini.',
        404 => 'Data tidak ditemukan atau tidak tersedia di tenant ini.',
        429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
        _ => 'Data gagal dimuat. Periksa koneksi dan coba lagi.',
      };
    }
    return 'Data gagal dimuat.';
  }

  Future<void> _load() async {
    final request = ++_requestId;
    _locationRequestId++;
    setState(() {
      _loading = true;
      _error = null;
      _profile = null;
      _current = null;
      _location = null;
      _locationError = null;
      _locationLoading = false;
    });
    try {
      final profile = await widget.repository.profile(
        widget.tenant.id,
        widget.employeeId,
      );
      final current = profile.currentAssignment == null
          ? null
          : await widget.repository.resolve(
              widget.tenant.id,
              profile.currentAssignment!,
            );
      if (!mounted || request != _requestId) return;
      setState(() {
        _profile = profile;
        _current = current;
      });
      if (profile.currentAssignment?.locationId != null) {
        _loadLocation();
      }
    } on DioException catch (error) {
      if (mounted && request == _requestId) {
        setState(() => _error = _message(error));
      }
    } on FormatException catch (error) {
      if (mounted && request == _requestId) {
        setState(() => _error = _message(error));
      }
    } finally {
      if (mounted && request == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _loadLocation() async {
    final locationId = _profile?.currentAssignment?.locationId;
    if (locationId == null) return;
    final request = ++_locationRequestId;
    setState(() {
      _location = null;
      _locationError = null;
      _locationLoading = true;
    });
    try {
      final location = await widget.repository.workLocation(
        widget.tenant.id,
        locationId,
      );
      if (mounted && request == _locationRequestId) {
        setState(() => _location = location);
      }
    } on DioException catch (error) {
      if (mounted && request == _locationRequestId) {
        setState(() => _locationError = _message(error));
      }
    } on FormatException catch (error) {
      if (mounted && request == _locationRequestId) {
        setState(() => _locationError = _message(error));
      }
    } finally {
      if (mounted && request == _locationRequestId) {
        setState(() => _locationLoading = false);
      }
    }
  }

  void _openShift() {
    setState(() => _section = _ProfileSection.shift);
    if (_schedules == null && !_scheduleLoading && _scheduleError == null) {
      _loadSchedules(1);
    }
  }

  Future<void> _assignSchedule(EmployeeListItem employee) async {
    final saved = await widget.onAssignSchedule!(employee);
    if (mounted && saved) _loadSchedules(1);
  }

  Future<void> _loadSchedules(int page) async {
    final request = ++_scheduleRequestId;
    setState(() {
      _schedulePage = page;
      _schedules = null;
      _scheduleError = null;
      _scheduleLoading = true;
    });
    try {
      final result = await widget.repository.schedules(
        widget.tenant.id,
        widget.employeeId,
        page,
      );
      if (mounted && request == _scheduleRequestId) {
        setState(() => _schedules = result);
      }
    } on DioException catch (error) {
      if (mounted && request == _scheduleRequestId) {
        setState(() => _scheduleError = _message(error));
      }
    } on FormatException catch (error) {
      if (mounted && request == _scheduleRequestId) {
        setState(() => _scheduleError = _message(error));
      }
    } finally {
      if (mounted && request == _scheduleRequestId) {
        setState(() => _scheduleLoading = false);
      }
    }
  }

  Future<void> _openContact(Uri uri) async {
    var opened = false;
    try {
      opened =
          await (widget.launchUri?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (mounted && !opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aplikasi untuk membuka kontak tidak tersedia.'),
        ),
      );
    }
  }

  Future<void> _openEdit(EmployeeProfile profile) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeEditScreen(
          tenant: widget.tenant,
          profile: profile,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    widget.onProfileUpdated?.call();
    _load();
  }

  Future<void> _loadHistory() async {
    final request = ++_historyRequestId;
    setState(() {
      _historyLoading = true;
      _historyError = null;
      _history = null;
    });
    try {
      final history = await widget.repository.assignments(
        widget.tenant.id,
        widget.employeeId,
      );
      if (mounted && request == _historyRequestId) {
        setState(() => _history = history);
      }
    } on DioException catch (error) {
      if (mounted && request == _historyRequestId) {
        setState(() => _historyError = _message(error));
      }
    } on FormatException catch (error) {
      if (mounted && request == _historyRequestId) {
        setState(() => _historyError = _message(error));
      }
    } finally {
      if (mounted && request == _historyRequestId) {
        setState(() => _historyLoading = false);
      }
    }
  }

  void _openAssignments() {
    setState(() => _section = _ProfileSection.assignments);
    if (_history == null && !_historyLoading && _historyError == null) {
      _loadHistory();
    }
  }

  void _openRecords(_ProfileSection section) {
    setState(() => _section = section);
    _loadRecords();
  }

  Future<void> _loadRecords() async {
    final section = _section;
    final request = ++_recordsRequestId;
    setState(() {
      _recordsLoading = true;
      _recordsError = null;
      if (section == _ProfileSection.contracts) {
        _contracts = null;
      } else {
        _documents = null;
      }
    });
    try {
      if (section == _ProfileSection.contracts) {
        final records = await widget.repository.contracts(
          widget.tenant.id,
          widget.employeeId,
        );
        if (mounted && request == _recordsRequestId) {
          setState(() => _contracts = records);
        }
      } else {
        final records = await widget.repository.documents(
          widget.tenant.id,
          widget.employeeId,
        );
        if (mounted && request == _recordsRequestId) {
          setState(() => _documents = records);
        }
      }
    } on DioException catch (error) {
      if (mounted && request == _recordsRequestId) {
        setState(() => _recordsError = _message(error));
      }
    } on FormatException catch (error) {
      if (mounted && request == _recordsRequestId) {
        setState(() => _recordsError = _message(error));
      }
    } finally {
      if (mounted && request == _recordsRequestId) {
        setState(() => _recordsLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text(
          'Profil Karyawan',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: AppSkeleton(rows: 4),
            )
          : _error != null
          ? _Message(message: _error!, onRetry: _load)
          : profile == null
          ? const _Message(message: 'Data karyawan tidak tersedia.')
          : SingleChildScrollView(
              child: Stack(
                children: [
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 150,
                    child: ClipRRect(
                      borderRadius: AppRadius.header,
                      child: BrandSwoosh(child: SizedBox.expand()),
                    ),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Reveal(child: _profileCard(profile)),
                            const SizedBox(height: 16),
                            _tabs(),
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: Reveal(
                                key: ValueKey(_section),
                                child: switch (_section) {
                                  _ProfileSection.overview => _personalData(
                                    profile,
                                  ),
                                  _ProfileSection.location =>
                                    _locationSection(),
                                  _ProfileSection.shift => _shiftSection(),
                                  _ProfileSection.others => _otherOptions(
                                    profile,
                                  ),
                                  _ProfileSection.assignments => Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _otherOptions(profile),
                                      _assignments(),
                                    ],
                                  ),
                                  _ProfileSection.contracts ||
                                  _ProfileSection.documents => Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _otherOptions(profile),
                                      _records(),
                                    ],
                                  ),
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _profileCard(EmployeeProfile profile) {
    final employee = profile.employee;
    return _Panel(
      shadow: true,
      child: Column(
        children: [
          EmployeePhoto(
            key: ValueKey(
              '${widget.tenant.id}:${employee.id}:${profile.hasPhoto}',
            ),
            tenantId: widget.tenant.id,
            employeeId: employee.id,
            name: employee.name,
            hasPhoto: profile.hasPhoto,
            radius: 48,
            repository: widget.repository,
          ),
          const SizedBox(height: 12),
          Text(
            employee.name,
            textAlign: TextAlign.center,
            style: AppTypography.pageTitle.copyWith(fontSize: 22),
          ),
          if (_current?.position != null)
            Text(
              _current!.position!,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          const SizedBox(height: 6),
          _Status(employee.status),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 24) / 4;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: width,
                    child: _Action(
                      icon: AppIcons.phoneOutlined,
                      label: 'Telepon',
                      onTap:
                          profile.phone == null || profile.phone!.trim().isEmpty
                          ? null
                          : () => _openContact(
                              Uri(scheme: 'tel', path: profile.phone!.trim()),
                            ),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _Action(
                      icon: AppIcons.mailOutlineRounded,
                      label: 'Email',
                      onTap:
                          employee.email == null ||
                              employee.email!.trim().isEmpty
                          ? null
                          : () => _openContact(
                              Uri(
                                scheme: 'mailto',
                                path: employee.email!.trim(),
                              ),
                            ),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _Action(
                      icon: AppIcons.calendarMonthOutlined,
                      label: 'Jadwal',
                      onTap: _openShift,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _Action(
                      icon: AppIcons.editOutlined,
                      label: 'Edit',
                      onTap: widget.tenant.isOwner
                          ? () => _openEdit(profile)
                          : null,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _personalData(EmployeeProfile profile) {
    final employee = profile.employee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Informasi Karyawan'),
        const SizedBox(height: 10),
        _Panel(
          shadow: true,
          child: Column(
            children: [
              _Info(
                AppIcons.badgeOutlined,
                'NIK',
                employee.number,
                divider: true,
              ),
              _Info(
                AppIcons.mailOutline,
                'Email',
                employee.email,
                divider: true,
              ),
              _Info(
                AppIcons.phoneOutlined,
                'No. Telepon',
                profile.phone,
                divider: true,
              ),
              _Info(
                AppIcons.accountTreeOutlined,
                'Departemen',
                _current?.department,
                divider: true,
              ),
              _Info(
                AppIcons.workOutline,
                'Jabatan',
                _current?.position,
                divider: true,
              ),
              _Info(
                AppIcons.calendarMonthOutlined,
                'Tanggal Masuk',
                _date(profile.joinDate),
                divider: true,
              ),
              _Info(
                AppIcons.shieldOutlined,
                'Status',
                _statusText(employee.status),
                status: employee.status,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _assignments() {
    final current = _current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _Panel(
          color: AppColors.mint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading('Penugasan Saat Ini'),
              if (current == null)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('Belum ada penugasan saat ini.'),
                )
              else ...[
                _Info(
                  AppIcons.accountTreeOutlined,
                  'Departemen',
                  current.department,
                ),
                _Info(AppIcons.workOutline, 'Jabatan', current.position),
                _Info(
                  AppIcons.locationOnOutlined,
                  'Lokasi Kerja',
                  current.location,
                ),
                _Info(
                  AppIcons.calendarMonthOutlined,
                  'Mulai Berlaku',
                  _date(current.assignment.from),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Heading('Riwayat Penugasan'),
              const SizedBox(height: 12),
              if (_historyLoading)
                const AppSkeleton(rows: 2, bare: true)
              else if (_historyError != null)
                _Message(message: _historyError!, onRetry: _loadHistory)
              else if (_history == null || _history!.isEmpty)
                const Text('Belum ada riwayat penugasan.')
              else
                ..._history!.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 5),
                          child: Icon(
                            AppIcons.circle,
                            size: 10,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.position ?? 'Jabatan tidak tersedia',
                                style: AppTypography.cardTitle,
                              ),
                              Text(
                                item.department ?? 'Departemen tidak tersedia',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                '${_date(item.assignment.from)} – ${item.assignment.to == null ? 'Tanpa tanggal akhir' : _date(item.assignment.to!)}',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabs() {
    final selected = switch (_section) {
      _ProfileSection.overview => 0,
      _ProfileSection.location => 1,
      _ProfileSection.shift => 2,
      _ => 3,
    };
    final labels = ['Data Diri', 'Penugasan Lokasi', 'Shift', 'Lainnya'];
    return AppCard(
      padding: const EdgeInsets.all(5),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(labels.length, (index) {
            final active = selected == index;
            return InkWell(
              borderRadius: AppRadius.field,
              onTap: () {
                if (index == 2) {
                  _openShift();
                } else {
                  setState(() {
                    _section = switch (index) {
                      0 => _ProfileSection.overview,
                      1 => _ProfileSection.location,
                      _ => _ProfileSection.others,
                    };
                  });
                }
              },
              child: AnimatedContainer(
                duration: AppMotion.reduced(context)
                    ? Duration.zero
                    : AppMotion.medium,
                curve: AppMotion.move,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0),
                  borderRadius: AppRadius.field,
                ),
                child: Text(
                  labels[index],
                  style: TextStyle(
                    color: active ? Colors.white : AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _locationSection() {
    final assignment = _profile?.currentAssignment;
    final location = _location;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Lokasi Penugasan',
          subtitle: 'Lokasi kerja pada penugasan HR saat ini.',
        ),
        const SizedBox(height: 14),
        if (_locationLoading)
          const AppSkeleton(rows: 2, bare: true)
        else if (_locationError != null)
          _Message(message: _locationError!, onRetry: _loadLocation)
        else if (assignment?.locationId == null)
          const EmptyState(
            'Belum ada lokasi pada penugasan saat ini.',
            icon: AppIcons.locationOnOutlined,
          )
        else if (location != null)
          _Panel(
            shadow: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconTile(AppIcons.locationOnOutlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(location.name, style: AppTypography.cardTitle),
                      Text(
                        location.address?.trim().isNotEmpty == true
                            ? location.address!
                            : 'Alamat tidak tersedia',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        location.radiusMeters == null
                            ? 'Radius belum diatur'
                            : 'Radius: ${location.radiusMeters} m',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Berlaku: ${_date(assignment!.from)} – ${assignment.to == null ? 'Tanpa tanggal akhir' : _date(assignment.to!)}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _Status(location.isActive ? 'active' : 'inactive'),
              ],
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'Status menunjukkan status lokasi; kelayakan absensi ditentukan server.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 20),
        EmployeeAdditionalLocations(
          key: ValueKey('${widget.tenant.id}:${widget.employeeId}'),
          tenantId: widget.tenant.id,
          employeeId: widget.employeeId,
          repository: widget.repository,
        ),
      ],
    );
  }

  Widget _shiftSection() {
    final result = _schedules;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Riwayat jadwal'),
        if (widget.tenant.canAccessAdminDashboard &&
            widget.onAssignSchedule != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _assignSchedule(_profile!.employee),
            icon: const Icon(AppIcons.add),
            label: const Text('Beri jadwal khusus'),
          ),
        ],
        const SizedBox(height: 12),
        if (_scheduleLoading)
          const AppSkeleton(rows: 2, bare: true)
        else if (_scheduleError != null)
          _Message(
            message: _scheduleError!,
            onRetry: () => _loadSchedules(_schedulePage),
          )
        else if (result != null) ...[
          if (result.assignments.isEmpty)
            const EmptyState(
              'Belum ada penugasan jadwal.',
              icon: AppIcons.eventNoteOutlined,
            )
          else
            for (final item in result.assignments)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name ?? 'Nama jadwal tidak tersedia',
                        style: AppTypography.cardTitle,
                      ),
                      Text(
                        '${_date(item.from)} – ${item.to == null ? 'Tanpa tanggal akhir' : _date(item.to!)}',
                      ),
                    ],
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(
                onPressed: result.page > 1
                    ? () => _loadSchedules(result.page - 1)
                    : null,
                child: const Text('Sebelumnya'),
              ),
              TextButton(
                onPressed: result.page < result.lastPage
                    ? () => _loadSchedules(result.page + 1)
                    : null,
                child: const Text('Berikutnya'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _otherOptions(EmployeeProfile profile) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _option('Penugasan', _ProfileSection.assignments, _openAssignments),
      _option(
        'Kontrak',
        _ProfileSection.contracts,
        () => _openRecords(_ProfileSection.contracts),
      ),
      _option(
        'Dokumen',
        _ProfileSection.documents,
        () => _openRecords(_ProfileSection.documents),
      ),
    ],
  );

  Widget _option(
    String label,
    _ProfileSection section,
    VoidCallback onTap,
  ) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: _section == section ? AppColors.mint : AppColors.surface,
      side: BorderSide(
        color: _section == section ? AppColors.primaryLight : AppColors.border,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    child: Text(label),
  );

  Future<void> _openDocument(EmployeeDocument document) async {
    setState(() => _openingDocumentId = document.id);
    final opened = await openPrivateFile(
      () => widget.repository.documentLink(
        widget.tenant.id,
        widget.employeeId,
        document.id,
      ),
      openLink: widget.openLink,
    );
    if (!mounted) return;
    setState(() => _openingDocumentId = null);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dokumen tidak dapat dibuka.')),
      );
    }
  }

  Widget _records() {
    final contracts = _section == _ProfileSection.contracts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Heading(contracts ? 'Kontrak Karyawan' : 'Dokumen Karyawan'),
              const SizedBox(height: 12),
              if (_recordsLoading)
                const AppSkeleton(rows: 2, bare: true)
              else if (_recordsError != null)
                _Message(message: _recordsError!, onRetry: _loadRecords)
              else if (contracts && (_contracts?.isEmpty ?? true))
                const Text('Belum ada kontrak.')
              else if (!contracts && (_documents?.isEmpty ?? true))
                const Text('Belum ada dokumen.')
              else if (contracts)
                ..._contracts!.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.number, style: AppTypography.cardTitle),
                        Text('${item.type} · ${item.status}'),
                        Text(
                          '${_date(item.start)} – ${item.end == null ? 'Tanpa tanggal akhir' : _date(item.end!)}',
                        ),
                        if (item.notes != null && item.notes!.isNotEmpty)
                          Text(item.notes!),
                      ],
                    ),
                  ),
                )
              else
                ..._documents!.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: AppTypography.cardTitle),
                        Text(item.type),
                        Text(item.filename),
                        if (widget.tenant.isOwner)
                          TextButton.icon(
                            onPressed: _openingDocumentId == null
                                ? () => _openDocument(item)
                                : null,
                            icon: const Icon(AppIcons.downloadOutlined),
                            label: Text(
                              _openingDocumentId == item.id
                                  ? 'Membuka...'
                                  : 'Buka dokumen',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (!contracts && !widget.tenant.isOwner)
                const Text('Hanya owner yang dapat membuka berkasnya.'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  final Color color;
  final bool shadow;
  const _Panel({
    required this.child,
    this.color = AppColors.surface,
    this.shadow = false,
  });
  @override
  Widget build(BuildContext context) =>
      AppCard(color: color, raised: shadow, child: child);
}

class _Info extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final bool divider;
  final String? status;
  const _Info(
    this.icon,
    this.label,
    this.value, {
    this.divider = false,
    this.status,
  });
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: status != null
                  ? Align(
                      alignment: Alignment.centerRight,
                      child: _Status(status!),
                    )
                  : Text(
                      value == null || value!.isEmpty ? '—' : value!,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ],
        ),
      ),
      if (divider)
        const Padding(
          padding: EdgeInsets.only(left: 29),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
    ],
  );
}

class _Heading extends StatelessWidget {
  final String title;
  const _Heading(this.title);
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const IconTile.gold(AppIcons.workOutline, size: 36),
      const SizedBox(width: 10),
      Expanded(child: SectionTitle(title)),
    ],
  );
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _Action({required this.icon, required this.label, this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: PressScale(
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.tile,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onTap == null)
                IconTile(
                  icon,
                  color: AppColors.textDisabled,
                  background: AppColors.surfaceVariant,
                )
              else
                IconTile(icon),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: onTap == null
                        ? AppColors.textDisabled
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const _Message({required this.message, this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
    child: LoadFailure(message: message, onRetry: onRetry),
  );
}

class _Status extends StatelessWidget {
  final String value;
  const _Status(this.value);
  @override
  Widget build(BuildContext context) =>
      StatusBadge(_statusText(value), tone: employeeTone(value));
}

String _statusText(String status) => switch (status) {
  'active' => 'Aktif',
  'inactive' => 'Tidak aktif',
  'suspended' => 'Ditangguhkan',
  'resigned' => 'Mengundurkan diri',
  'terminated' => 'Diberhentikan',
  _ => status,
};

String _date(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
