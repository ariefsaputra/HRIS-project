import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/reveal.dart';

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Padding(
      padding: EdgeInsets.only(top: topInset + 24),
      child: Column(
        children: revealAll([
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.reduced(context)
                ? Duration.zero
                : AppMotion.draw,
            curve: AppMotion.move,
            builder: (context, value, _) =>
                BrandLogo(size: 96, progress: AlwaysStoppedAnimation(value)),
          ),
          const SizedBox(height: 18),
          const Text(
            'ORVANTA',
            style: TextStyle(
              fontFamily: AppTypography.headingFont,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const Text(
            'H R I S',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
              color: AppColors.goldDeep,
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Masuk ke Akun Anda',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.headingFont,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Kelola absensi, data karyawan, payroll, '
            'dan layanan HR perusahaan Anda.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ]),
      ),
    );
  }
}
