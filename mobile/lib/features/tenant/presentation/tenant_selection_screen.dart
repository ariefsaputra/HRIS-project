import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../models/tenant_model.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/reveal.dart';

class TenantSelectionScreen extends StatelessWidget {
  final List<TenantModel> tenants;
  final ValueChanged<TenantModel> onSelected;
  final VoidCallback onLogout;

  const TenantSelectionScreen({
    super.key,
    required this.tenants,
    required this.onSelected,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: revealAll([
                const Align(
                  alignment: Alignment.centerLeft,
                  child: IconTile(AppIcons.apartmentRounded, size: 64),
                ),
                const SizedBox(height: 20),
                const Text('Pilih perusahaan', style: AppTypography.pageTitle),
                const SizedBox(height: 6),
                const Text(
                  'Akun Anda terdaftar di beberapa perusahaan. Untuk berganti '
                  'perusahaan nanti, keluar lalu masuk kembali.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                for (final tenant in tenants)
                  MenuCard(
                    leading: InitialAvatar(tenant.name, radius: 22),
                    title: tenant.name,
                    description: _roleLabel(tenant),
                    onTap: () => onSelected(tenant),
                  ),
                const SizedBox(height: 8),
                TextButton(onPressed: onLogout, child: const Text('Keluar')),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static String _roleLabel(TenantModel tenant) => switch (tenant.role) {
    'owner' => 'Pemilik',
    'hr' => 'HR',
    'employee' => 'Karyawan',
    _ => 'Role belum dikenali',
  };
}
