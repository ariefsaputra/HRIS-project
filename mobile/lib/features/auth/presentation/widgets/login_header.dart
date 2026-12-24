import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Padding(
      padding: EdgeInsets.only(top: topInset + 24),
      child: Column(
        children: [
          Image.asset(
            'assets/images/orvanta_logo.png',
            width: 96,
            height: 96,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 8),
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
              color: AppColors.accent,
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
        ],
      ),
    );
  }
}
