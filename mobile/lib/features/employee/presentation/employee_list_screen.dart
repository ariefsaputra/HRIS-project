import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/employee_list_repository.dart';
import '../data/employee_profile_repository.dart';
import 'employee_add_screen.dart';
import 'employee_photo.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/wave_header.dart';

class EmployeeListScreen extends StatelessWidget {
  final TenantModel tenant;
  final ValueChanged<EmployeeAddMethod>? onAddSelected;
  final EmployeeListRepository repository;
  final int refreshVersion;
  final int activeFilterVersion;
  final ValueChanged<EmployeeListItem>? onEmployeeSelected;
  final EmployeeProfileRepository? profileRepository;

  const EmployeeListScreen({
    super.key,
    required this.tenant,
    this.onAddSelected,
    required this.repository,
    this.refreshVersion = 0,
    this.activeFilterVersion = 0,
    this.onEmployeeSelected,
    this.profileRepository,
  });

  Future<void> _showAddMethods(BuildContext context) async {
    final selected = await showModalBottomSheet<EmployeeAddMethod>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle(
                  'Tambah karyawan',
                  subtitle:
                      'Tambah satu karyawan di sini, atau impor banyak karyawan lewat portal web.',
                ),
                const SizedBox(height: 16),
                MenuCard(
                  leading: const IconTile(AppIcons.personAddAlt1Outlined),
                  title: 'Tambah satu',
                  description: 'Isi data untuk satu karyawan.',
                  onTap: () =>
                      Navigator.pop(sheetContext, EmployeeAddMethod.single),
                ),
                MenuCard(
                  leading: const IconTile.gold(AppIcons.uploadFileOutlined),
                  title: 'Upload batch',
                  description: 'Tambahkan beberapa karyawan melalui berkas.',
                  onTap: () =>
                      Navigator.pop(sheetContext, EmployeeAddMethod.batch),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (context.mounted && selected != null) {
      onAddSelected?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        child: Column(
          children: [
            WaveHeader(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: WaveHeaderText(
                      title: 'Karyawan',
                      subtitle: 'Kelola data karyawan dan penugasan lokasi.',
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.filled(
                    tooltip: 'Tambah karyawan',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.goldLight,
                      foregroundColor: AppColors.primaryDark,
                      disabledBackgroundColor: Colors.white54,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: onAddSelected == null
                        ? null
                        : () => _showAddMethods(context),
                    icon: const Icon(AppIcons.addRounded, size: 28),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _EmployeeResults(
                        tenant: tenant,
                        repository: repository,
                        refreshVersion: refreshVersion,
                        activeFilterVersion: activeFilterVersion,
                        onEmployeeSelected: onEmployeeSelected,
                        profileRepository: profileRepository,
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
}

/// Status yang hanya tampil sebagai chip saat dipilih dari menu filter.
const _otherStatuses = {
  'suspended': 'Ditangguhkan',
  'resigned': 'Mengundurkan diri',
  'terminated': 'Diberhentikan',
};

class _EmployeeResults extends StatefulWidget {
  final TenantModel tenant;
  final EmployeeListRepository repository;
  final int refreshVersion;
  final int activeFilterVersion;
  final ValueChanged<EmployeeListItem>? onEmployeeSelected;
  final EmployeeProfileRepository? profileRepository;

  const _EmployeeResults({
    required this.tenant,
    required this.repository,
    required this.refreshVersion,
    required this.activeFilterVersion,
    this.onEmployeeSelected,
    this.profileRepository,
  });

  @override
  State<_EmployeeResults> createState() => _EmployeeResultsState();
}

class _EmployeeResultsState extends State<_EmployeeResults> {
  final _searchController = TextEditingController();
  EmployeeListPage? _result;
  String _search = '';
  String? _status;
  String? _error;
  int _requestedPage = 1;
  int _requestId = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void didUpdateWidget(covariant _EmployeeResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _searchController.clear();
      _search = '';
      _status = null;
      _load(1);
    } else if (oldWidget.activeFilterVersion != widget.activeFilterVersion) {
      _searchController.clear();
      _search = '';
      _status = 'active';
      _load(1);
    } else if (oldWidget.refreshVersion != widget.refreshVersion) {
      _load(1);
    }
  }

  @override
  void dispose() {
    _requestId++;
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      _requestedPage = page;
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.repository.list(
        tenantId: widget.tenant.id,
        page: page,
        search: _search,
        status: _status,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() => _result = result);
    } on DioException catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = switch (error.response?.statusCode) {
          401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
          403 => 'Anda tidak memiliki izin melihat daftar karyawan.',
          400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
          429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
          _ => 'Daftar karyawan gagal dimuat. Periksa koneksi dan coba lagi.',
        };
      });
    } on FormatException {
      if (!mounted || requestId != _requestId) return;
      setState(() => _error = 'Respons daftar karyawan tidak valid.');
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  void _applySearch() {
    _search = _searchController.text.trim();
    _load(1);
  }

  void _selectStatus(String? status) {
    if (_status != status) {
      _status = status;
      _load(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                maxLength: 255,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _applySearch(),
                decoration: InputDecoration(
                  hintText: 'Cari karyawan',
                  prefixIcon: const Icon(AppIcons.searchRounded),
                  counterText: '',
                  suffixIcon: IconButton(
                    tooltip: 'Cari',
                    onPressed: _applySearch,
                    icon: const Icon(AppIcons.arrowForwardRounded),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.field,
                side: const BorderSide(color: AppColors.border),
              ),
              child: PopupMenuButton<String>(
                tooltip: 'Filter karyawan',
                icon: const Icon(AppIcons.filterListRounded),
                onSelected: (value) =>
                    _selectStatus(value == 'all' ? null : value),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'all', child: Text('Semua')),
                  PopupMenuItem(value: 'active', child: Text('Aktif')),
                  PopupMenuItem(value: 'inactive', child: Text('Nonaktif')),
                  PopupMenuItem(
                    value: 'suspended',
                    child: Text('Ditangguhkan'),
                  ),
                  PopupMenuItem(
                    value: 'resigned',
                    child: Text('Mengundurkan diri'),
                  ),
                  PopupMenuItem(
                    value: 'terminated',
                    child: Text('Diberhentikan'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (status, label) in [
              (null, 'Semua'),
              ('active', 'Aktif'),
              ('inactive', 'Nonaktif'),
              if (_otherStatuses[_status] case final label?) (_status, label),
            ])
              ChoiceChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label),
                    if (_status == status && result != null)
                      Text(' (${result.total})'),
                  ],
                ),
                selected: _status == status,
                selectedColor: AppColors.primary,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: _status == status
                      ? Colors.white
                      : AppColors.textSecondary,
                ),
                onSelected: (_) => _selectStatus(status),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const AppSkeleton(rows: 5)
        else if (_error != null)
          LoadFailure(message: _error!, onRetry: () => _load(_requestedPage))
        else if (result != null) ...[
          if (result.employees.isEmpty)
            EmptyState(
              _search.isEmpty && _status != null
                  ? 'Tidak ada karyawan dengan status ini.'
                  : _search.isEmpty
                  ? 'Belum ada karyawan pada halaman ini.'
                  : 'Tidak ada karyawan yang cocok dengan pencarian.',
              icon: AppIcons.groupsRounded,
            )
          else
            for (final (index, employee) in result.employees.indexed)
              Reveal(
                index: index,
                child: _EmployeeCard(
                  employee,
                  tenantId: widget.tenant.id,
                  photoRepository: widget.profileRepository,
                  onTap: widget.onEmployeeSelected == null
                      ? null
                      : () => widget.onEmployeeSelected!(employee),
                ),
              ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                '${result.total} karyawan · Halaman ${result.currentPage}',
                style: AppTypography.caption,
              ),
              Wrap(
                children: [
                  IconButton(
                    tooltip: 'Sebelumnya',
                    onPressed: result.currentPage > 1
                        ? () => _load(result.currentPage - 1)
                        : null,
                    icon: const Icon(AppIcons.chevronLeftRounded),
                  ),
                  IconButton(
                    tooltip: 'Berikutnya',
                    onPressed: result.currentPage < result.lastPage
                        ? () => _load(result.currentPage + 1)
                        : null,
                    icon: const Icon(AppIcons.chevronRightRounded),
                  ),
                ],
              ),
            ],
          ),
          TextButton.icon(
            onPressed: () => _load(1),
            icon: const Icon(AppIcons.refreshRounded),
            label: const Text('Muat ulang'),
          ),
        ],
      ],
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final EmployeeListItem employee;
  final VoidCallback? onTap;
  final String tenantId;
  final EmployeeProfileRepository? photoRepository;

  const _EmployeeCard(
    this.employee, {
    this.onTap,
    required this.tenantId,
    this.photoRepository,
  });

  @override
  Widget build(BuildContext context) {
    final status = switch (employee.status) {
      'active' => 'Aktif',
      'inactive' => 'Tidak aktif',
      'suspended' => 'Ditangguhkan',
      'resigned' => 'Mengundurkan diri',
      'terminated' => 'Diberhentikan',
      _ => employee.status,
    };
    return AppCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          if (photoRepository != null)
            EmployeePhoto(
              key: ValueKey('$tenantId:${employee.id}:${employee.hasPhoto}'),
              tenantId: tenantId,
              employeeId: employee.id,
              name: employee.name,
              hasPhoto: employee.hasPhoto,
              radius: 25,
              repository: photoRepository!,
            )
          else
            InitialAvatar(employee.name, radius: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(employee.name, style: AppTypography.cardTitle),
                const SizedBox(height: 4),
                StatusBadge(status, tone: employeeTone(employee.status)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onTap != null)
            const Icon(
              AppIcons.chevronRightRounded,
              color: AppColors.textSecondary,
            ),
        ],
      ),
    );
  }
}
