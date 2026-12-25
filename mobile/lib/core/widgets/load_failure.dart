import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Pesan gagal memuat dengan tombol untuk mencoba lagi.
class LoadFailure extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const LoadFailure({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    );
  }
}
