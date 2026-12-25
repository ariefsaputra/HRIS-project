import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/brand_landscape.dart';
import '../../../../core/widgets/reveal.dart';

class LoginFooter extends StatelessWidget {
  const LoginFooter({super.key});

  @override
  Widget build(BuildContext context) => const Reveal(
    index: 3,
    offset: 60,
    child: SizedBox(
      width: double.infinity,
      height: 90,
      child: BrandLandscape(),
    ),
  );
}
