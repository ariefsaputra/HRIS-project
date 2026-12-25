import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/load_failure.dart';
import '../../../core/widgets/reveal.dart';
import '../../tenant/models/tenant_model.dart';
import '../announcement_text.dart';
import '../data/announcement_repository.dart';

/// Isi satu pesan. Membukanya menandai pesan sudah dibaca.
class EmployeeAnnouncementScreen extends StatefulWidget {
  final TenantModel tenant;
  final String announcementId;
  final AnnouncementRepository repository;
  final VoidCallback? onRead;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;

  const EmployeeAnnouncementScreen({
    super.key,
    required this.tenant,
    required this.announcementId,
    required this.repository,
    this.onRead,
    this.appBar,
    this.bottomNavigationBar,
  });

  @override
  State<EmployeeAnnouncementScreen> createState() =>
      _EmployeeAnnouncementScreenState();
}

class _EmployeeAnnouncementScreenState
    extends State<EmployeeAnnouncementScreen> {
  late Future<Announcement> _announcement;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _announcement = widget.repository.read(
      widget.tenant.id,
      widget.announcementId,
    );
    _announcement.then((_) => widget.onRead?.call()).ignore();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.appBar ?? AppBar(title: const Text('Pengumuman')),
      bottomNavigationBar: widget.bottomNavigationBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: FutureBuilder<Announcement>(
              future: _announcement,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const AppSkeleton();
                }
                if (snapshot.hasError) {
                  return LoadFailure(
                    message: 'Pengumuman tidak dapat dimuat.',
                    onRetry: () => setState(_load),
                  );
                }
                return _content(snapshot.requireData);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Announcement item) {
    final start = item.startsAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: revealAll([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile.gold(announcementIcon(item.type), size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    announcementTypeLabel(item.type),
                    style: AppTypography.caption,
                  ),
                  const SizedBox(height: 3),
                  Text(item.title, style: AppTypography.sectionTitle),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (item.isCancelled) ...[
          const InlineNotice.error('Pesan ini dibatalkan oleh perusahaan.'),
          const SizedBox(height: 14),
        ],
        if (start != null || item.location != null) ...[
          AppCard(
            child: Column(
              children: [
                if (start != null)
                  _detail(
                    AppIcons.calendarMonthOutlined,
                    'Waktu',
                    formatEventTime(start, item.endsAt),
                  ),
                if (start != null && item.location != null)
                  const SizedBox(height: 14),
                if (item.location case final location?)
                  _detail(AppIcons.locationOnOutlined, 'Lokasi', location),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        AppCard(
          child: SelectableText(
            item.body,
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Dikirim ${formatDateTime(item.createdAt)}'
          '${item.senderName == null ? '' : ' oleh ${item.senderName}'}',
          style: AppTypography.caption,
        ),
      ]),
    );
  }

  Widget _detail(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: AppColors.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.caption),
            const SizedBox(height: 2),
            SelectableText(
              value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ],
  );
}
