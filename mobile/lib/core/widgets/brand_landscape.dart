import 'package:material_ui/material_ui.dart';

/// Ilustrasi kota ORVANTA; tepi atasnya memudar ke warna halaman.
class BrandLandscape extends StatelessWidget {
  final BoxFit fit;

  const BrandLandscape({super.key, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x00FFFFFF), Colors.white],
      stops: [0, 0.4],
    ).createShader(bounds),
    child: Image.asset(
      'assets/images/orvanta_login_footer.png',
      fit: fit,
      alignment: Alignment.bottomCenter,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    ),
  );
}
