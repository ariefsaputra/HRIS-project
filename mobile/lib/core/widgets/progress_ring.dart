import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Meter melingkar yang mengisi sampai [value] (0 sampai 1).
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final Widget? child;

  const ProgressRing({
    super.key,
    required this.value,
    this.size = 84,
    this.child,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.clamp(0, 1)),
    duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.draw,
    curve: AppMotion.enter,
    builder: (context, current, child) => CustomPaint(
      painter: _RingPainter(current),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    ),
    child: child,
  );
}

class _RingPainter extends CustomPainter {
  final double value;

  const _RingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * pi, false, paint..color = AppColors.mint);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * value,
        false,
        paint..color = AppColors.primaryLight,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.value != value;
}
