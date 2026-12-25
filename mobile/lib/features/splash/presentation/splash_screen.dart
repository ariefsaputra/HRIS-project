import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/brand_landscape.dart';

class SplashScreen extends StatefulWidget {
  final ValueChanged<BuildContext>? onFinished;

  const SplashScreen({super.key, this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _progressAnimation;
  late final Animation<double> _ringAnimation;
  late final Animation<double> _nameAnimation;
  late final Animation<double> _footerAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.7, curve: Curves.easeOutCubic),
    );

    _scaleAnimation = Tween<double>(begin: 0.9, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.75, curve: Curves.easeOutBack),
      ),
    );

    _progressAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );

    _ringAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.12, 0.68, curve: Curves.easeInOutCubic),
    );

    _nameAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 0.62, curve: AppMotion.enter),
    );

    _footerAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.5, curve: AppMotion.enter),
    );

    _controller.forward().whenComplete(() {
      if (mounted) {
        widget.onFinished?.call(context);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isWide = screenSize.width > 700;
    final isCompact = screenSize.height < 680;
    final logoSize = isCompact ? 112.0 : (isWide ? 148.0 : 132.0);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFEFB), AppColors.background],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: isWide ? 190 : 180,
            child: const CustomPaint(painter: _SplashBackgroundPainter()),
          ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: isWide ? 700 : double.infinity,
                height: isWide ? 175 : screenSize.height * 0.19,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: Offset(0, reduced ? 0 : 0.5),
                    end: Offset.zero,
                  ).animate(_footerAnimation),
                  child: BrandLandscape(
                    fit: isWide ? BoxFit.contain : BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20,
                ),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: Offset(0, reduced ? 0 : 0.05),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: _controller,
                            curve: const Interval(
                              0,
                              0.75,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                        ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScaleTransition(
                          scale: reduced
                              ? kAlwaysCompleteAnimation
                              : _scaleAnimation,
                          child: BrandLogo(
                            size: logoSize,
                            progress: reduced
                                ? kAlwaysCompleteAnimation
                                : _ringAnimation,
                          ),
                        ),

                        SizedBox(height: isCompact ? 24 : 30),

                        AnimatedBuilder(
                          animation: _nameAnimation,
                          builder: (context, _) => Text(
                            'ORVANTA',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontFamily: AppTypography.headingFont,
                              fontSize: isWide ? 32 : 29,
                              fontWeight: FontWeight.w700,
                              letterSpacing: reduced
                                  ? 2.4
                                  : 10 - 7.6 * _nameAnimation.value,
                              color: AppColors.primary,
                            ),
                          ),
                        ),

                        const SizedBox(height: 9),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.5),
                            ),
                          ),
                          child: const Text(
                            'H R I S',
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.2,
                              color: AppColors.goldDeep,
                            ),
                          ),
                        ),

                        SizedBox(height: isCompact ? 14 : 18),

                        Text(
                          'Human Resource Information System',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppColors.textSecondary,
                                letterSpacing: 0.1,
                              ),
                        ),

                        SizedBox(height: isCompact ? 28 : 38),

                        SizedBox(
                          width: isCompact ? 180 : 200,
                          child: Column(
                            children: [
                              AnimatedBuilder(
                                animation: _progressAnimation,
                                builder: (context, child) =>
                                    LinearProgressIndicator(
                                      value: _progressAnimation.value,
                                      minHeight: 4,
                                      borderRadius: AppRadius.pill,
                                      color: AppColors.gold,
                                      backgroundColor: AppColors.border,
                                    ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Menyiapkan aplikasi...',
                                style: AppTypography.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashBackgroundPainter extends CustomPainter {
  const _SplashBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final greenPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primaryLight, AppColors.primaryDark],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.fill;

    final sagePaint = Paint()
      ..color = AppColors.sage.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    final goldPaint = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final greenPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.52, 0)
      ..cubicTo(
        size.width * 0.38,
        size.height * 0.48,
        size.width * 0.16,
        size.height * 0.34,
        0,
        size.height * 0.88,
      )
      ..close();

    final sagePath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.74, 0)
      ..cubicTo(
        size.width * 0.56,
        size.height * 0.63,
        size.width * 0.24,
        size.height * 0.43,
        0,
        size.height,
      )
      ..close();

    final goldPath = Path()
      ..moveTo(0, size.height * 0.88)
      ..cubicTo(
        size.width * 0.16,
        size.height * 0.34,
        size.width * 0.38,
        size.height * 0.48,
        size.width * 0.52,
        0,
      );

    canvas.drawPath(sagePath, sagePaint);
    canvas.drawPath(greenPath, greenPaint);
    canvas.drawPath(goldPath, goldPaint);
  }

  @override
  bool shouldRepaint(covariant _SplashBackgroundPainter oldDelegate) {
    return false;
  }
}
