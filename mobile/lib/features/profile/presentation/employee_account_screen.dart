import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/models/user_model.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../tenant/models/tenant_model.dart';

void openChangePassword(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => const ChangePasswordScreen()),
);

class EmployeeAccountScreen extends StatelessWidget {
  final UserModel user;
  final TenantModel tenant;
  final VoidCallback? onLogout;

  const EmployeeAccountScreen({
    super.key,
    required this.user,
    required this.tenant,
    this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        child: Column(
          children: [
            Stack(
              children: [
                Container(
                  height: 72,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(32),
                    ),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: _AccountCard(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const CircleAvatar(
                              radius: 34,
                              backgroundColor: AppColors.successBackground,
                              child: Icon(
                                AppIcons.personOutlineRounded,
                                size: 38,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user.name,
                                    style: const TextStyle(
                                      fontFamily: AppTypography.headingFont,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    user.email,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        AppIcons.apartmentRounded,
                                        size: 17,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          tenant.name,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 13,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AccountCard(
                        child: Column(
                          children: [
                            const _AccountMenuItem(
                              icon: AppIcons.personOutlineRounded,
                              title: 'Profil Saya',
                              subtitle: 'Data pribadi dan kontak',
                            ),
                            const _AccountDivider(),
                            _AccountMenuItem(
                              icon: AppIcons.lockOutlineRounded,
                              title: 'Ubah Kata Sandi',
                              subtitle: 'Perbarui kata sandi akun',
                              onTap: () => openChangePassword(context),
                            ),
                            const _AccountDivider(),
                            const _AccountMenuItem(
                              icon: AppIcons.notificationsNoneRounded,
                              title: 'Notifikasi',
                              subtitle: 'Atur notifikasi aplikasi',
                            ),
                            const _AccountDivider(),
                            const _AccountMenuItem(
                              icon: AppIcons.settingsOutlined,
                              title: 'Pengaturan',
                              subtitle: 'Preferensi aplikasi',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _AccountCard(
                        child: _AccountMenuItem(
                          icon: AppIcons.infoOutlineRounded,
                          title: 'Tentang Aplikasi',
                          subtitle: 'Informasi aplikasi',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Menu yang redup belum tersedia.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      if (onLogout != null) ...[
                        const SizedBox(height: 24),
                        OutlinedButton.icon(
                          onPressed: onLogout,
                          icon: const Icon(AppIcons.logoutRounded),
                          label: const Text('Keluar'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.errorBackground,
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                            minimumSize: const Size.fromHeight(52),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _AccountCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class _AccountMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _AccountMenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.successBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(AppIcons.chevronRightRounded),
    );
  }
}

class _AccountDivider extends StatelessWidget {
  const _AccountDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, color: AppColors.border);
  }
}
