import 'package:material_ui/material_ui.dart';

/// Durasi dan kurva gerak bersama.
///
/// Gerak hanya dipakai saat isi masuk, berpindah, atau disentuh. Selain
/// penanda sedang memuat, tidak ada animasi yang berulang terus.
abstract final class AppMotion {
  static const quick = Duration(milliseconds: 140);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 520);
  static const draw = Duration(milliseconds: 1100);

  /// Jeda antarbagian saat isi masuk berurutan.
  static const stagger = Duration(milliseconds: 55);

  static const enter = Curves.easeOutCubic;
  static const move = Curves.easeInOutCubicEmphasized;
  static const pop = Curves.easeOutBack;

  /// Benar bila pengguna meminta gerak dikurangi di setelan ponsel.
  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
}
