import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_motion.dart';
import 'app_radius.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static const _buttonShape = RoundedRectangleBorder(
    borderRadius: AppRadius.field,
  );
  static const _buttonText = TextStyle(
    fontFamily: AppTypography.bodyFont,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  static ThemeData get light {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          secondary: AppColors.accent,
          surface: AppColors.surface,
          onSurface: AppColors.textPrimary,
          error: AppColors.error,
          onError: Colors.white,
        );

    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadius.field,
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,

      scaffoldBackgroundColor: AppColors.background,

      fontFamily: AppTypography.bodyFont,
      textTheme: AppTypography.textTheme,

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.headingFont,
          color: AppColors.primary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        prefixIconColor: _focusColor,
        suffixIconColor: _focusColor,
        hintStyle: const TextStyle(color: AppColors.textDisabled, fontSize: 14),
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 14,
        ),
        floatingLabelStyle: const TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
        border: field(AppColors.border),
        enabledBorder: field(AppColors.border),
        focusedBorder: field(AppColors.primary, 1.5),
        errorBorder: field(AppColors.error),
        focusedErrorBorder: field(AppColors.error, 1.5),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style:
            FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 52),
              elevation: 0,
              shape: _buttonShape,
              textStyle: _buttonText,
            ).copyWith(
              backgroundBuilder: _gradient,
              foregroundBuilder: _pressScale,
            ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
          minimumSize: const Size(double.infinity, 48),
          side: const BorderSide(color: Color(0xFFB9CEC5)),
          shape: _buttonShape,
          textStyle: _buttonText,
        ).copyWith(foregroundBuilder: _pressScale),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          shape: _buttonShape,
          textStyle: _buttonText,
        ).copyWith(foregroundBuilder: _pressScale),
      ),

      listTileTheme: const ListTileThemeData(
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.bodyFont,
          color: AppColors.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.4,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: AppTypography.bodyFont,
          color: AppColors.textSecondary,
          fontSize: 12.5,
          height: 1.5,
        ),
        iconColor: AppColors.primary,
      ),

      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(26)),
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.sage,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),

      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.tile),
      ),

      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryDark,
        contentTextStyle: TextStyle(
          fontFamily: AppTypography.bodyFont,
          color: Colors.white,
          fontSize: 13,
          height: 1.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.tile),
      ),

      chipTheme: const ChipThemeData(
        backgroundColor: AppColors.surface,
        side: BorderSide(color: AppColors.border),
        shape: StadiumBorder(),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.mint,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.bodyFont,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
        ),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primaryLight,
        circularTrackColor: AppColors.mint,
        strokeCap: StrokeCap.round,
      ),

      dividerColor: AppColors.border,
      dividerTheme: const DividerThemeData(color: AppColors.border),

      visualDensity: VisualDensity.standard,
    );
  }

  static final _focusColor = WidgetStateColor.resolveWith(
    (states) => states.contains(WidgetState.focused)
        ? AppColors.primary
        : AppColors.textSecondary,
  );

  static Widget _gradient(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => states.contains(WidgetState.disabled)
      ? child ?? const SizedBox.shrink()
      : DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: AppRadius.field,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primaryLight, AppColors.primary],
            ),
          ),
          child: child,
        );

  /// Isi tombol mengecil saat ditekan, seragam di seluruh aplikasi.
  static Widget _pressScale(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => AnimatedScale(
    scale: states.contains(WidgetState.pressed) && !AppMotion.reduced(context)
        ? 0.95
        : 1,
    duration: AppMotion.quick,
    child: child,
  );
}
