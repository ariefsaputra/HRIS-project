import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/page_parts.dart';
import '../../../core/widgets/reveal.dart';
import '../../../core/widgets/self_service_request_scaffold.dart';
import '../../tenant/models/tenant_model.dart';
import '../announcement_text.dart';
import '../data/announcement_repository.dart';

class EmployeeAnnouncementsScreen extends StatefulWidget {
  final TenantModel tenant;
  final AnnouncementRepository repository;

  /// Membuka satu pesan; selesai saat karyawan kembali ke daftar.
  final Future<void> Function(String id) onOpen;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeAnnouncementsScreen({
    super.key,
    required this.tenant,
    required this.repository,
    required this.onOpen,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeAnnouncementsScreen> createState() =>
      _EmployeeAnnouncementsScreenState();
}

class _EmployeeAnnouncementsScreenState
    extends State<EmployeeAnnouncementsScreen> {
  late Future<AnnouncementPage> _result;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  void _load(int page) {
    _page = page;
    _result = widget.repository.list(widget.tenant.id, page);
  }

  Future<void> _open(Announcement announcement) async {
    await widget.onOpen(announcement.id);
    if (mounted) setState(() => _load(_page));
  }

  @override
  Widget build(BuildContext context) {
    return SelfServiceRequestScaffold(
      title: 'Pengumuman',
      description:
          'Pengumuman, pengingat, meeting, dan kunjungan dari perusahaan.',
      appBar: widget.appBar,
      bottomNavigationBar: widget.bottomNavigationBar,
      children: [
        FutureBuilder<AnnouncementPage>(
          future: _result,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppSkeleton();
            }
            if (snapshot.hasError) {
              return LoadFailure(
                message: 'Pengumuman tidak dapat dimuat.',
                onRetry: () => setState(() => _load(_page)),
              );
            }
            final result = snapshot.requireData;
            if (result.announcements.isEmpty) {
              return const EmptyState(
                'Belum ada pengumuman untuk Anda.',
                icon: AppIcons.campaignOutlined,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, item) in result.announcements.indexed)
                  Reveal(index: index, child: _card(item)),
                ListPager(
                  summary: '${result.announcements.length} pesan',
                  page: result.page,
                  lastPage: result.lastPage,
                  onPage: (page) => setState(() => _load(page)),
                  onReload: () => setState(() => _load(_page)),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _card(Announcement item) => AppCard(
    margin: const EdgeInsets.only(bottom: 12),
    onTap: () => _open(item),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile.gold(announcementIcon(item.type)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: AppTypography.cardTitle),
              const SizedBox(height: 3),
              Text(switch (item.startsAt) {
                final DateTime start =>
                  '${announcementTypeLabel(item.type)} · '
                      '${formatEventTime(start, item.endsAt)}',
                null =>
                  '${announcementTypeLabel(item.type)} · dikirim '
                      '${formatDateTime(item.createdAt)}',
              }, style: AppTypography.caption),
              if (item.isCancelled || !item.isRead) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.isCancelled)
                      const StatusBadge('Dibatalkan', tone: BadgeTone.negative),
                    if (!item.isRead)
                      const StatusBadge(
                        'Belum dibaca',
                        tone: BadgeTone.waiting,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(
          AppIcons.chevronRightRounded,
          size: 20,
          color: AppColors.textSecondary,
        ),
      ],
    ),
  );
}
