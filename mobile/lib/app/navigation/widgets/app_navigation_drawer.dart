import 'package:material_ui/material_ui.dart';
import 'package:absensi/core/theme/app_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../features/auth/models/user_model.dart';
import '../../../features/tenant/models/tenant_model.dart';
import 'global_bottom_navigation.dart';

class DrawerShortcut {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  const DrawerShortcut({
    required this.label,
    required this.icon,
    required this.onPressed,
  });
}

class AppNavigationDrawer extends StatelessWidget {
  final UserModel user;
  final TenantModel tenant;
  final List<NavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final List<DrawerShortcut> shortcuts;

  const AppNavigationDrawer({
    super.key,
    required this.user,
    required this.tenant,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.shortcuts,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/images/orvanta_logo.png',
                  width: 40,
                  height: 40,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'ORVANTA HRIS',
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: AppColors.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup menu',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(AppIcons.closeRounded),
                  color: AppColors.primary,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(color: Colors.white.withValues(alpha: 0.2)),
                  const SizedBox(height: 6),
                  Text(
                    tenant.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _DrawerHeading('MENU UTAMA'),
            const SizedBox(height: 6),
            for (var index = 0; index < items.length; index++)
              _DrawerItem(
                label: items[index].label,
                icon: index == selectedIndex
                    ? items[index].activeIcon
                    : items[index].icon,
                selected: index == selectedIndex,
                onTap: () {
                  Navigator.of(context).pop();
                  onItemSelected(index);
                },
              ),
            if (shortcuts.isNotEmpty) ...[
              const SizedBox(height: 18),
              const _DrawerHeading('LAINNYA'),
              const SizedBox(height: 6),
              for (final shortcut in shortcuts)
                _DrawerItem(
                  label: shortcut.label,
                  icon: shortcut.icon,
                  onTap: () {
                    Navigator.of(context).pop();
                    shortcut.onPressed();
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DrawerHeading extends StatelessWidget {
  final String text;

  const _DrawerHeading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      minTileHeight: 48,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      selected: selected,
      selectedTileColor: const Color(0xFFE5F1E9),
      leading: Icon(
        icon,
        color: selected ? AppColors.primary : AppColors.textSecondary,
        size: 22,
      ),
      title: Text(
        label,
        style: TextStyle(
          color: selected ? AppColors.primary : AppColors.textPrimary,
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}
