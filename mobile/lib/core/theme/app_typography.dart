import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static const String headingFont = 'PlusJakartaSans';
  static const String bodyFont = 'Inter';

  // Heading styles use Plus Jakarta Sans.
  static TextStyle _heading({
    required double size,
    required FontWeight weight,
    double height = 1.3,
  }) {
    return TextStyle(
      fontFamily: headingFont,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: AppColors.textPrimary,
    );
  }

  // Body and interface styles use Inter.
  static TextStyle _body({
    required double size,
    required FontWeight weight,
    double height = 1.5,
    Color color = AppColors.textPrimary,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
    );
  }

  static final TextTheme textTheme = TextTheme(
    displayLarge: _heading(size: 32, weight: FontWeight.w700),
    displayMedium: _heading(size: 28, weight: FontWeight.w700),
    displaySmall: _heading(size: 24, weight: FontWeight.w700),
    headlineLarge: _heading(size: 24, weight: FontWeight.w700),
    headlineMedium: _heading(size: 20, weight: FontWeight.w700),
    headlineSmall: _heading(size: 18, weight: FontWeight.w600),
    titleLarge: _heading(size: 18, weight: FontWeight.w600),
    titleMedium: _heading(size: 16, weight: FontWeight.w600),
    titleSmall: _body(size: 14, weight: FontWeight.w600),
    bodyLarge: _body(size: 16, weight: FontWeight.w400),
    bodyMedium: _body(size: 14, weight: FontWeight.w400),
    bodySmall: _body(
      size: 12,
      weight: FontWeight.w400,
      color: AppColors.textSecondary,
    ),
    labelLarge: _body(size: 14, weight: FontWeight.w600),
    labelMedium: _body(
      size: 12,
      weight: FontWeight.w500,
      color: AppColors.textSecondary,
    ),
    labelSmall: _body(
      size: 11,
      weight: FontWeight.w500,
      color: AppColors.textSecondary,
    ),
  );
}
