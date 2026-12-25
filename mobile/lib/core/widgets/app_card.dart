import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_typography.dart';

/// Permukaan putih standar. Bila [onTap] diisi, kartu mengecil sedikit saat
/// ditekan supaya sentuhan terasa.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;
  final bool raised;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.color = AppColors.surface,
    this.raised = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: PressScale(
      enabled: onTap != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadius.card,
          border: Border.all(color: AppColors.border),
          boxShadow: raised ? AppShadows.raised : AppShadows.card,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: AppRadius.card,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.card,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    ),
  );
}

/// Mengecilkan [child] selama ditekan tanpa mengambil alih sentuhannya.
class PressScale extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const PressScale({super.key, required this.child, this.enabled = true});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _set(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || AppMotion.reduced(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: AppMotion.quick,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Ikon di dalam kotak bernada lembut.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  const IconTile(
    this.icon, {
    super.key,
    this.color = AppColors.primary,
    this.background = AppColors.mint,
    this.size = 44,
  });

  const IconTile.gold(this.icon, {super.key, this.size = 44})
    : color = AppColors.goldDeep,
      background = AppColors.goldBackground;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, color: color, size: size * 0.52),
  );
}

/// Kartu menu: ikon, judul, penjelasan, dan panah.
class MenuCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String description;
  final VoidCallback onTap;
  final Color color;

  const MenuCard({
    super.key,
    required this.leading,
    required this.title,
    required this.description,
    required this.onTap,
    this.color = AppColors.surface,
  });

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    color: color,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        leading,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.cardTitle),
              const SizedBox(height: 3),
              Text(description, style: AppTypography.caption),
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

/// Label dan nilai dalam satu baris, misalnya "Status: Selesai".
class LabeledText extends StatelessWidget {
  final String label;
  final String value;

  const LabeledText(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label: ',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        TextSpan(
          text: value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
    style: const TextStyle(fontSize: 13, height: 1.5),
  );
}
