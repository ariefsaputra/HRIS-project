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

class EmployeeListScreen extends StatelessWidget {
  final TenantModel tenant;
  final ValueChanged<EmployeeAddMethod>? onAddSelected;
  final bool canCreateSingle;
  final EmployeeListRepository? repository;
  final int refreshVersion;
  final int activeFilterVersion;
  final ValueChanged<EmployeeListItem>? onEmployeeSelected;
  final EmployeeProfileRepository? profileRepository;

  const EmployeeListScreen({
    super.key,
    required this.tenant,
    this.onAddSelected,
    this.canCreateSingle = false,
    this.repository,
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
                const Text(
                  'Tambah karyawan',
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  canCreateSingle
                      ? 'Tambah satu karyawan di sini, atau impor banyak karyawan lewat portal web.'
                      : 'Pilih cara menambahkan karyawan. Saat ini tersedia sebagai pratinjau.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                _AddMethodCard(
                  icon: AppIcons.personAddAlt1Outlined,
                  title: 'Tambah satu',
                  description: 'Isi data untuk satu karyawan.',
                  onTap: () =>
                      Navigator.pop(sheetContext, EmployeeAddMethod.single),
                ),
                const SizedBox(height: 10),
                _AddMethodCard(
                  icon: AppIcons.uploadFileOutlined,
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
            Container(
              color: AppColors.primary,
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Karyawan',
                              style: TextStyle(
                                fontFamily: AppTypography.headingFont,
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.8,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Kelola data karyawan dan penugasan lokasi.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filled(
                        tooltip: 'Tambah karyawan',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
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
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (repository != null)
                        _EmployeeResults(
                          tenant: tenant,
                          repository: repository!,
                          refreshVersion: refreshVersion,
                          activeFilterVersion: activeFilterVersion,
                          onEmployeeSelected: onEmployeeSelected,
                          profileRepository: profileRepository,
                        )
                      else ...[
                        const TextField(
                          enabled: false,
                          decoration: InputDecoration(
                            hintText: 'Cari karyawan',
                            prefixIcon: Icon(AppIcons.searchRounded),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 32,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(
                                  alpha: 0.04,
                                ),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF6F0),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(
                                  AppIcons.peopleOutlineRounded,
                                  color: AppColors.primary,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Data karyawan belum terhubung',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTypography.headingFont,
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Daftar karyawan akan tersedia setelah integrasi '
                                'dengan sistem selesai.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
                borderRadius: BorderRadius.circular(12),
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
                  PopupMenuItem(
                    enabled: false,
                    child: Text('Filter nonaktif belum tersedia'),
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
            ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Semua'),
                  if (_status == null && result != null)
                    Text(' (${result.total})'),
                ],
              ),
              selected: _status == null,
              selectedColor: AppColors.primary,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: _status == null ? Colors.white : AppColors.textSecondary,
              ),
              onSelected: (_) => _selectStatus(null),
            ),
            ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Aktif'),
                  if (_status == 'active' && result != null)
                    Text(' (${result.total})'),
                ],
              ),
              selected: _status == 'active',
              selectedColor: AppColors.primary,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: _status == 'active'
                    ? Colors.white
                    : AppColors.textSecondary,
              ),
              onSelected: (_) => _selectStatus('active'),
            ),
            const Tooltip(
              message: 'Filter nonaktif belum tersedia.',
              child: ChoiceChip(
                label: Text('Nonaktif'),
                selected: false,
                onSelected: null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          _ListMessage(
            title: _error!,
            action: TextButton(
              onPressed: () => _load(_requestedPage),
              child: const Text('Coba lagi'),
            ),
          )
        else if (result != null) ...[
          if (result.employees.isEmpty)
            _ListMessage(
              title: _search.isEmpty
                  ? 'Belum ada karyawan pada halaman ini.'
                  : 'Tidak ada karyawan yang cocok dengan pencarian.',
            )
          else
            ...result.employees.map(
              (employee) => _EmployeeCard(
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
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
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

class _ListMessage extends StatelessWidget {
  final String title;
  final Widget? action;

  const _ListMessage({required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(title, textAlign: TextAlign.center),
          ?action,
        ],
      ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    if (photoRepository != null)
                      EmployeePhoto(
                        key: ValueKey(
                          '$tenantId:${employee.id}:${employee.hasPhoto}',
                        ),
                        tenantId: tenantId,
                        employeeId: employee.id,
                        name: employee.name,
                        hasPhoto: employee.hasPhoto,
                        radius: 25,
                        repository: photoRepository!,
                      )
                    else
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: AppColors.successBackground,
                        child: Text(
                          employee.name.characters.first.toUpperCase(),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            employee.name,
                            style: const TextStyle(
                              fontFamily: AppTypography.headingFont,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: employee.status == 'active'
                                  ? AppColors.successBackground
                                  : AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddMethodCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _AddMethodCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF6F0),
                  borderRadius: BorderRadius.circular(14),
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
                        fontFamily: AppTypography.headingFont,
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                AppIcons.chevronRightRounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
