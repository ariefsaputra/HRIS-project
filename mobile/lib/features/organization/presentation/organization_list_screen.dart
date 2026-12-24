import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/organization_repository.dart';

enum OrganizationCategory {
  department(
    title: 'Departemen',
    description: 'Informasi departemen perusahaan Anda.',
    listTitle: 'Daftar departemen',
    searchHint: 'Cari departemen',
    unavailable: 'Data departemen belum terhubung',
    icon: AppIcons.accountTreeOutlined,
  ),
  position(
    title: 'Jabatan',
    description: 'Informasi jabatan perusahaan Anda.',
    listTitle: 'Daftar jabatan',
    searchHint: 'Cari jabatan',
    unavailable: 'Data jabatan belum terhubung',
    icon: AppIcons.workOutlineRounded,
  );

  final String title;
  final String description;
  final String listTitle;
  final String searchHint;
  final String unavailable;
  final IconData icon;

  const OrganizationCategory({
    required this.title,
    required this.description,
    required this.listTitle,
    required this.searchHint,
    required this.unavailable,
    required this.icon,
  });
}

class OrganizationListScreen extends StatelessWidget {
  final OrganizationCategory category;
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final OrganizationRepository? repository;

  const OrganizationListScreen({
    super.key,
    required this.category,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.title,
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  category.description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          AppIcons.apartmentRounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PERUSAHAAN',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              tenant.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: AppTypography.headingFont,
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  category.listTitle,
                  style: const TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (repository != null) ...[
                  const SizedBox(height: 14),
                  _OrganizationResults(
                    tenant: tenant,
                    category: category,
                    repository: repository!,
                  ),
                ] else ...[
                  const SizedBox(height: 5),
                  const Text(
                    'Pencarian tersedia setelah data terhubung.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    enabled: false,
                    decoration: InputDecoration(
                      hintText: category.searchHint,
                      prefixIcon: const Icon(AppIcons.searchRounded),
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
                          color: AppColors.primary.withValues(alpha: 0.04),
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
                          child: Icon(
                            category.icon,
                            color: AppColors.primary,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          category.unavailable,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: AppTypography.headingFont,
                            color: AppColors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Data akan tersedia setelah integrasi '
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
    );
  }
}

class _OrganizationResults extends StatefulWidget {
  final TenantModel tenant;
  final OrganizationCategory category;
  final OrganizationRepository repository;

  const _OrganizationResults({
    required this.tenant,
    required this.category,
    required this.repository,
  });

  @override
  State<_OrganizationResults> createState() => _OrganizationResultsState();
}

class _OrganizationResultsState extends State<_OrganizationResults> {
  final _searchController = TextEditingController();
  OrganizationPage? _result;
  String _search = '';
  String? _error;
  bool _loading = false;
  int _requestId = 0;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void didUpdateWidget(covariant _OrganizationResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.category != widget.category ||
        oldWidget.repository != widget.repository) {
      _searchController.clear();
      _search = '';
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
      _page = page;
      _loading = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await widget.repository.list(
        tenantId: widget.tenant.id,
        kind: switch (widget.category) {
          OrganizationCategory.department => OrganizationKind.department,
          OrganizationCategory.position => OrganizationKind.position,
        },
        page: page,
        search: _search,
      );
      if (mounted && requestId == _requestId) {
        setState(() => _result = result);
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat data organisasi.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Data organisasi gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons data organisasi tidak valid.');
      }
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

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchController,
          maxLength: 255,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _applySearch(),
          decoration: InputDecoration(
            hintText: widget.category.searchHint,
            prefixIcon: const Icon(AppIcons.searchRounded),
            counterText: '',
            suffixIcon: IconButton(
              tooltip: 'Cari',
              onPressed: _applySearch,
              icon: const Icon(AppIcons.arrowForwardRounded),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (result.items.isEmpty)
            const Text('Tidak ada data organisasi yang ditemukan.')
          else
            for (final item in result.items)
              Card(
                child: ListTile(
                  title: Text(item.name),
                  subtitle: Text(
                    '${item.code} · ${item.isActive ? 'Aktif' : 'Nonaktif'}',
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} data · Halaman ${result.currentPage}'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: result.currentPage > 1
                        ? () => _load(result.currentPage - 1)
                        : null,
                    child: const Text('Sebelumnya'),
                  ),
                  TextButton(
                    onPressed: result.currentPage < result.lastPage
                        ? () => _load(result.currentPage + 1)
                        : null,
                    child: const Text('Berikutnya'),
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
