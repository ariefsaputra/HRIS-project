import 'package:material_ui/material_ui.dart';

/// Bayangan bernada hijau supaya kartu menyatu dengan latar gading.
abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A103D32), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F103D32), blurRadius: 22, offset: Offset(0, 8)),
  ];

  static const raised = [
    BoxShadow(color: Color(0x0F103D32), blurRadius: 4, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x24103D32), blurRadius: 32, offset: Offset(0, 14)),
  ];
}
