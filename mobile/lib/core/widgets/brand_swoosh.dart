import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Latar hijau dengan pita emas dari logo ORVANTA.
///
/// Pita tergambar dari kiri ke kanan sekali saat latar pertama kali tampil.
class BrandSwoosh extends StatelessWidget {
  final Widget child;

  const BrandSwoosh({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.draw,
    curve: Curves.easeInOutCubic,
    builder: (context, value, child) =>
        CustomPaint(painter: _SwooshPainter(value), child: child),
    child: child,
  );
}

class _SwooshPainter extends CustomPainter {
  final double progress;

  const _SwooshPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Warna atas sama dengan app bar supaya keduanya menyatu.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.primary, AppColors.primaryDark],
        ).createShader(rect),
    );

    final w = size.width;
    final h = size.height;
    // Bagian bawah pita naik perlahan sambil pita emas tergambar.
    final lift = (1 - progress) * h * 0.18;
    final curve = Path()
      ..moveTo(w * 0.44, h + 2)
      ..cubicTo(
        w * 0.64,
        h * 0.98 + lift,
        w * 0.8,
        h * 0.76 + lift,
        w + 2,
        h * 0.5 + lift,
      );
    canvas.drawPath(
      Path.from(curve)
        ..lineTo(w + 2, h + 2)
        ..close(),
      Paint()..color = AppColors.primaryLight.withValues(alpha: 0.55),
    );
    final lower = Path()
      ..moveTo(w * 0.56, h + 2)
      ..cubicTo(w * 0.74, h * 0.98, w * 0.86, h * 0.82, w + 2, h * 0.68 + lift)
      ..lineTo(w + 2, h + 2)
      ..close();
    canvas.drawPath(
      lower,
      Paint()..color = AppColors.primaryDark.withValues(alpha: 0.35),
    );

    final metric = curve.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.gold, AppColors.goldLight, AppColors.gold],
          stops: [0.35, 0.75, 1],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
