import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/models/user_model.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../tenant/models/tenant_model.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/brand_swoosh.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/reveal.dart';

void openChangePassword(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => const ChangePasswordScreen()),
);

class EmployeeAccountScreen extends StatelessWidget {
  final UserModel user;
  final TenantModel tenant;
  final VoidCallback onProfilePressed;
  final VoidCallback? onLogout;

  const EmployeeAccountScreen({
    super.key,
    required this.user,
    required this.tenant,
    required this.onProfilePressed,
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
                const ClipRRect(
                  borderRadius: AppRadius.header,
                  child: BrandSwoosh(
                    child: SizedBox(height: 96, width: double.infinity),
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Reveal(
                        child: AppCard(
                          raised: true,
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              InitialAvatar(user.name, radius: 34),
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
                    children: revealAll(from: 1, [
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            _AccountMenuItem(
                              icon: AppIcons.personOutlineRounded,
                              title: 'Profil Saya',
                              subtitle: 'Data kepegawaian Anda',
                              onTap: onProfilePressed,
                            ),
                            const _AccountDivider(),
                            _AccountMenuItem(
                              icon: AppIcons.lockOutlineRounded,
                              title: 'Ubah Kata Sandi',
                              subtitle: 'Perbarui kata sandi akun',
                              onTap: () => openChangePassword(context),
                            ),
                          ],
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
                    ]),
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

class _AccountMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AccountMenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: IconTile(icon),
      title: Text(title, style: AppTypography.cardTitle),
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
