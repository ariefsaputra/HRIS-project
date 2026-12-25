import 'package:material_ui/material_ui.dart';

abstract final class AppRadius {
  static const field = BorderRadius.all(Radius.circular(14));
  static const tile = BorderRadius.all(Radius.circular(14));
  static const card = BorderRadius.all(Radius.circular(20));
  static const header = BorderRadius.vertical(bottom: Radius.circular(32));
  static const pill = BorderRadius.all(Radius.circular(99));
}
