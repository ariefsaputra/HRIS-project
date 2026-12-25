import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

enum BadgeTone { positive, waiting, negative, neutral }

/// Penanda status: titik berwarna dan teks, jadi tidak bergantung pada warna.
class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;

  const StatusBadge(this.label, {super.key, required this.tone});

  @override
  Widget build(BuildContext context) {
    final (color, background) = switch (tone) {
      BadgeTone.positive => (AppColors.primaryLight, AppColors.mint),
      BadgeTone.waiting => (AppColors.goldDeep, AppColors.goldBackground),
      BadgeTone.negative => (AppColors.errorDeep, AppColors.errorBackground),
      BadgeTone.neutral => (AppColors.textSecondary, AppColors.surfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nada untuk status pengajuan cuti, lembur, dan koreksi.
BadgeTone requestTone(String status) => switch (status) {
  'pending' => BadgeTone.waiting,
  'approved' => BadgeTone.positive,
  'rejected' => BadgeTone.negative,
  _ => BadgeTone.neutral,
};

BadgeTone employeeTone(String status) => switch (status) {
  'active' => BadgeTone.positive,
  'suspended' => BadgeTone.waiting,
  _ => BadgeTone.neutral,
};
