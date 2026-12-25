import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Meminta kepastian sebelum tindakan yang mengubah data.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        TextButton(
          style: TextButton.styleFrom(backgroundColor: AppColors.mint),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Tombol utama di dalam dialog: selebar isinya, tidak memenuhi baris.
final compactButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size(64, 44),
);
