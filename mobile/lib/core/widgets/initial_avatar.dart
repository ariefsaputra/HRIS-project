import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Huruf depan nama di atas warna yang tetap untuk nama yang sama.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;

  const InitialAvatar(this.name, {super.key, this.radius = 21});

  static (Color, Color) colors(String name) =>
      name.codeUnits.fold(0, (sum, unit) => sum + unit).isEven
      ? (AppColors.primary, AppColors.mint)
      : (AppColors.goldDeep, AppColors.goldBackground);

  @override
  Widget build(BuildContext context) {
    final (color, background) = colors(name);
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        style: TextStyle(
          fontFamily: AppTypography.headingFont,
          color: color,
          fontSize: radius * 0.75,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
