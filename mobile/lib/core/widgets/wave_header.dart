import 'package:material_ui/material_ui.dart';

import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import 'brand_swoosh.dart';
import 'reveal.dart';

/// Blok header hijau dengan sudut bawah membulat dan pita emas ORVANTA.
class WaveHeader extends StatelessWidget {
  final Widget child;

  const WaveHeader({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ClipRRect(
        borderRadius: AppRadius.header,
        child: BrandSwoosh(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WaveHeaderText extends StatelessWidget {
  final String title;
  final String subtitle;

  const WaveHeaderText({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: revealAll([
        // Judul satu kata tidak boleh terpotong pada huruf besar.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: AppTypography.headingFont,
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Sisi kanan disisakan untuk pita emas.
        Padding(
          padding: const EdgeInsets.only(right: 40),
          child: Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ]),
    );
  }
}
