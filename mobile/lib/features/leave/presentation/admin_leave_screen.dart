import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_unavailable_summary_card.dart';
import '../../tenant/models/tenant_model.dart';
import '../data/admin_leave_repository.dart';

class AdminLeaveScreen extends StatelessWidget {
  final TenantModel tenant;
  final Widget? bottomNavigationBar;
  final PreferredSizeWidget? appBar;
  final AdminLeaveRepository? repository;

  const AdminLeaveScreen({
    super.key,
    required this.tenant,
    this.bottomNavigationBar,
    this.appBar,
    this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar ?? AppBar(title: const Text('Cuti')),
      bottomNavigationBar: bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pengajuan cuti',
                  style: TextStyle(
                    fontFamily: AppTypography.headingFont,
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Pantau pengajuan cuti karyawan perusahaan Anda.',
                  style: TextStyle(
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
                if (repository != null)
                  _LeaveResults(tenant: tenant, repository: repository!)
                else ...[
                  const Text(
                    'Ringkasan pengajuan',
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Data ringkasan belum terhubung.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 12) / 2;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: width,
                            child: AppUnavailableSummaryCard(
                              title: 'Menunggu',
                              icon: AppIcons.scheduleRounded,
                            ),
                          ),
                          SizedBox(
                            width: width,
                            child: AppUnavailableSummaryCard(
                              title: 'Disetujui',
                              icon: AppIcons.checkCircleOutlineRounded,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Daftar pengajuan',
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 32,
                    ),
                    decoration: _cardDecoration(),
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
                            AppIcons.eventNoteRounded,
                            color: AppColors.primary,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Data cuti belum terhubung',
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
                          'Pengajuan cuti akan tersedia setelah integrasi '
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

class _LeaveResults extends StatefulWidget {
  final TenantModel tenant;
  final AdminLeaveRepository repository;

  const _LeaveResults({required this.tenant, required this.repository});

  @override
  State<_LeaveResults> createState() => _LeaveResultsState();
}

class _LeaveResultsState extends State<_LeaveResults> {
  AdminLeavePage? _result;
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
  void didUpdateWidget(covariant _LeaveResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id ||
        oldWidget.repository != widget.repository) {
      _load(1);
    }
  }

  @override
  void dispose() {
    _requestId++;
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
        page: page,
      );
      if (mounted && requestId == _requestId) {
        setState(() => _result = result);
      }
    } on DioException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = switch (error.response?.statusCode) {
            401 => 'Sesi tidak berlaku. Silakan masuk kembali.',
            403 => 'Anda tidak memiliki izin melihat cuti.',
            400 || 404 => 'Tenant tidak tersedia. Periksa kembali akses Anda.',
            429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
            _ => 'Cuti gagal dimuat. Periksa koneksi dan coba lagi.',
          };
        });
      }
    } on FormatException {
      if (mounted && requestId == _requestId) {
        setState(() => _error = 'Respons cuti tidak valid.');
      }
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Daftar pengajuan',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Semua pengajuan tenant. Persetujuan tidak tersedia di layar ini.',
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null) ...[
          Text(_error!),
          TextButton(
            onPressed: () => _load(_page),
            child: const Text('Coba lagi'),
          ),
        ] else if (result != null) ...[
          if (result.requests.isEmpty)
            const Text('Belum ada pengajuan cuti.')
          else
            for (final request in result.requests)
              Card(
                child: ListTile(
                  title: Text(request.employeeName),
                  subtitle: Text(
                    '${request.employeeNumber} · ${request.type}\n'
                    '${request.startDate} – ${request.endDate} · ${request.status}',
                  ),
                ),
              ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${result.total} pengajuan · Halaman ${result.page}'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: result.page > 1
                        ? () => _load(result.page - 1)
                        : null,
                    child: const Text('Sebelumnya'),
                  ),
                  TextButton(
                    onPressed: result.page < result.lastPage
                        ? () => _load(result.page + 1)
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

BoxDecoration _cardDecoration() {
  return BoxDecoration(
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
  );
}
