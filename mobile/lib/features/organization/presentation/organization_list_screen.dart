import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_typography.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/organization_repository.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';

enum OrganizationCategory {
  department(
    title: 'Departemen',
    description: 'Informasi departemen perusahaan Anda.',
    listTitle: 'Daftar departemen',
    searchHint: 'Cari departemen',
    icon: AppIcons.accountTreeOutlined,
  ),
  position(
    title: 'Jabatan',
    description: 'Informasi jabatan perusahaan Anda.',
    listTitle: 'Daftar jabatan',
    searchHint: 'Cari jabatan',
    icon: AppIcons.workOutlineRounded,
  );

  final String title;
  final String description;
  final String listTitle;
  final String searchHint;
  final IconData icon;

  const OrganizationCategory({
    required this.title,
    required this.description,
    required this.listTitle,
    required this.searchHint,
    required this.icon,
  });
}

class OrganizationListScreen extends StatelessWidget {
  final OrganizationCategory category;
  final TenantModel tenant;
  final PreferredSizeWidget appBar;
  final Widget bottomNavigationBar;
  final OrganizationRepository repository;

  const OrganizationListScreen({
    super.key,
    required this.category,
    required this.tenant,
    required this.appBar,
    required this.bottomNavigationBar,
    required this.repository,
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
              children: revealAll([
                PageIntro(
                  title: category.title,
                  description: category.description,
                ),
                const SizedBox(height: 22),
                CompanyBanner(tenant.name),
                const SizedBox(height: 28),
                SectionTitle(category.listTitle),
                const SizedBox(height: 14),
                _OrganizationResults(
                  tenant: tenant,
                  category: category,
                  repository: repository,
                ),
              ]),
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
          const AppSkeleton(rows: 4)
        else if (_error != null) ...[
          LoadFailure(message: _error!, onRetry: () => _load(_page)),
        ] else if (result != null) ...[
          if (result.items.isEmpty)
            const EmptyState(
              'Tidak ada data organisasi yang ditemukan.',
              icon: AppIcons.accountTreeOutlined,
            )
          else
            for (final (index, item) in result.items.indexed)
              Reveal(
                index: index,
                child: AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      InitialAvatar(item.name),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: AppTypography.cardTitle),
                            Text(item.code, style: AppTypography.caption),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        item.isActive ? 'Aktif' : 'Nonaktif',
                        tone: item.isActive
                            ? BadgeTone.positive
                            : BadgeTone.neutral,
                      ),
                    ],
                  ),
                ),
              ),
          ListPager(
            summary: '${result.total} data',
            page: result.currentPage,
            lastPage: result.lastPage,
            onPage: _load,
            onReload: () => _load(1),
          ),
        ],
      ],
    );
  }
}
