import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

/// Logo ORVANTA di atas lingkaran putih dengan cincin emas yang tergambar
/// mengikuti [progress].
class BrandLogo extends StatelessWidget {
  final double size;
  final Animation<double> progress;

  const BrandLogo({super.key, required this.size, required this.progress});

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _RingPainter(progress),
    child: Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.17),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: AppShadows.raised,
      ),
      child: Image.asset(
        'assets/images/orvanta_logo.png',
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Icon(
          AppIcons.businessRounded,
          size: size * 0.5,
          color: AppColors.primary,
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  final Animation<double> progress;

  _RingPainter(this.progress) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final value = progress.value.clamp(0.0, 1.0);
    if (value == 0) return;
    final rect = (Offset.zero & size).inflate(6);
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * value,
      false,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            AppColors.gold,
            AppColors.goldLight,
            AppColors.gold,
            AppColors.goldLight,
            AppColors.gold,
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
