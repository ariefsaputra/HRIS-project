import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Centang yang tergambar sekali di dalam lingkaran.
class SuccessCheck extends StatelessWidget {
  final double size;

  const SuccessCheck({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: AppMotion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    builder: (context, value, _) =>
        CustomPaint(size: Size.square(size), painter: _CheckPainter(value)),
  );
}

class _CheckPainter extends CustomPainter {
  final double progress;

  const _CheckPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final grow = AppMotion.pop.transform((progress / 0.55).clamp(0, 1));
    canvas.drawCircle(
      size.center(Offset.zero),
      max(0, size.width / 2 * grow),
      Paint()..color = AppColors.primaryLight,
    );
    final draw = ((progress - 0.4) / 0.6).clamp(0.0, 1.0);
    if (draw == 0) return;
    final path = Path()
      ..moveTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.72, size.height * 0.37);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * draw),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.09
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Riak melingkar di belakang [child], seperti sinyal lokasi.
///
/// Berhenti setelah tiga riak, kecuali [repeating] saat pencarian berjalan.
class PulseRings extends StatefulWidget {
  final Widget child;
  final double size;
  final bool repeating;

  const PulseRings({
    super.key,
    required this.child,
    required this.size,
    this.repeating = false,
  });

  @override
  State<PulseRings> createState() => _PulseRingsState();
}

class _PulseRingsState extends State<PulseRings>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || AppMotion.reduced(context)) return;
    _started = true;
    _controller.repeat(count: widget.repeating ? null : 3);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: CustomPaint(
      painter: _PulsePainter(_controller),
      child: Center(child: widget.child),
    ),
  );
}

class _PulsePainter extends CustomPainter {
  final Animation<double> animation;

  _PulsePainter(this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (!animation.isAnimating) return;
    for (final phase in const [0.0, 0.5]) {
      final value = (animation.value + phase) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        size.width / 2 * (0.55 + 0.45 * Curves.easeOut.transform(value)),
        Paint()..color = AppColors.sage.withValues(alpha: 0.42 * (1 - value)),
      );
    }
  }

  @override
  bool shouldRepaint(_PulsePainter oldDelegate) => false;
}

/// Kilau yang melintas dua kali untuk menandai tindakan utama yang tersedia.
class Sheen extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const Sheen({super.key, required this.child, this.enabled = true});

  @override
  State<Sheen> createState() => _SheenState();
}

class _SheenState extends State<Sheen> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void didUpdateWidget(covariant Sheen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled != oldWidget.enabled) _play();
  }

  void _play() {
    if (widget.enabled && !AppMotion.reduced(context)) {
      if (_controller.isDismissed) _controller.repeat(count: 2);
    } else {
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _SheenPainter(_controller),
    child: widget.child,
  );
}

class _SheenPainter extends CustomPainter {
  final Animation<double> animation;

  _SheenPainter(this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (!animation.isAnimating) return;
    final center = -0.3 + 1.6 * Curves.easeInOut.transform(animation.value);
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(center * 2 - 1.5, -0.4),
          end: Alignment(center * 2 - 0.5, 0.4),
          colors: const [
            Color(0x00F4D98B),
            Color(0x59F4D98B),
            Color(0x00F4D98B),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SheenPainter oldDelegate) => false;
}
