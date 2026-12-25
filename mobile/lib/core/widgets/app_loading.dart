import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_radius.dart';

/// Kerangka isi yang berkilau selama data dimuat.
class AppSkeleton extends StatefulWidget {
  final int rows;

  /// Tanpa kartu, untuk dipakai di dalam kartu yang sudah ada.
  final bool bare;

  const AppSkeleton({super.key, this.rows = 3, this.bare = false});

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-3 + 4 * _controller.value, -0.3),
            end: Alignment(-1 + 4 * _controller.value, 0.3),
            colors: const [
              Color(0x00FFFFFF),
              Color(0xB3FFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(bounds),
          child: child,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < widget.rows; row++)
              Container(
                margin: EdgeInsets.only(
                  bottom: row == widget.rows - 1 ? 0 : 12,
                ),
                padding: widget.bare
                    ? const EdgeInsets.symmetric(vertical: 4)
                    : const EdgeInsets.all(16),
                decoration: widget.bare
                    ? null
                    : BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.card,
                        border: Border.all(color: AppColors.border),
                      ),
                child: Row(
                  children: [
                    _bone(44, 44, 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: row.isEven ? 0.7 : 0.55,
                            child: _bone(null, 12, 6),
                          ),
                          const SizedBox(height: 9),
                          FractionallySizedBox(
                            widthFactor: row.isEven ? 0.45 : 0.8,
                            child: _bone(null, 10, 5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bone(double? width, double height, double radius) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE3EAE6),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
