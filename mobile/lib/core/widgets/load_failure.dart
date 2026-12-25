import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import 'app_card.dart';
import 'reveal.dart';
import 'state_visuals.dart';

/// Pesan gagal memuat dengan tombol untuk mencoba lagi.
class LoadFailure extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const LoadFailure({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) => _StateMessage(
    icon: const IconTile(
      AppIcons.cloudOffOutlined,
      size: 56,
      color: AppColors.errorDeep,
      background: AppColors.errorBackground,
    ),
    message: message,
    action: onRetry == null
        ? null
        : TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
  );
}

/// Keadaan kosong: belum ada data untuk ditampilkan.
class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;

  const EmptyState(this.message, {super.key, required this.icon});

  @override
  Widget build(BuildContext context) =>
      _StateMessage(icon: IconTile(icon, size: 56), message: message);
}

class _StateMessage extends StatelessWidget {
  final Widget icon;
  final String message;
  final Widget? action;

  const _StateMessage({required this.icon, required this.message, this.action});

  @override
  Widget build(BuildContext context) => Reveal(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 4), action!],
          ],
        ),
      ),
    ),
  );
}

enum NoticeTone { info, success, error }

/// Pesan singkat di dalam halaman, misalnya hasil penyimpanan.
class InlineNotice extends StatelessWidget {
  final String message;
  final NoticeTone tone;
  final Widget? action;

  const InlineNotice(
    this.message, {
    super.key,
    this.tone = NoticeTone.info,
    this.action,
  });

  const InlineNotice.error(this.message, {super.key, this.action})
    : tone = NoticeTone.error;

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (tone) {
      NoticeTone.info => (AppColors.primary, AppColors.mint),
      NoticeTone.success => (AppColors.primaryLight, AppColors.mint),
      NoticeTone.error => (AppColors.errorDeep, AppColors.errorBackground),
    };
    return Reveal(
      key: ValueKey(message),
      offset: 8,
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: background,
            borderRadius: AppRadius.tile,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (tone == NoticeTone.success)
                const SuccessCheck(size: 22)
              else
                Icon(AppIcons.infoOutlineRounded, size: 20, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: tone == NoticeTone.error
                        ? AppColors.errorDeep
                        : AppColors.textPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}
