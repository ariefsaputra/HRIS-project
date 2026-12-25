import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_shadows.dart';

class NavigationItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const NavigationItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class GlobalBottomNavigation extends StatelessWidget {
  final int selectedIndex;
  final List<NavigationItem> items;
  final ValueChanged<int> onItemSelected;

  const GlobalBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    // Hero menahan bilah ini di tempat saat halaman di atasnya berganti.
    return Hero(
      tag: 'global-bottom-navigation',
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          boxShadow: AppShadows.raised,
        ),
        child: Stack(
          children: [
            NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onItemSelected,
              elevation: 0,
              destinations: [
                for (final item in items)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: _PopIcon(item.activeIcon),
                    label: item.label,
                  ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: _GoldMarker(index: selectedIndex, count: items.length),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ikon yang membesar sekilas saat tabnya baru dipilih.
class _PopIcon extends StatelessWidget {
  final IconData icon;

  const _PopIcon(this.icon);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.7, end: 1),
    duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
    curve: AppMotion.pop,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: Icon(icon),
  );
}

/// Garis emas yang meluncur ke tab terpilih.
class _GoldMarker extends StatelessWidget {
  static const _width = 32.0;

  final int index;
  final int count;

  const _GoldMarker({required this.index, required this.count});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final slot = constraints.maxWidth / count;
      return TweenAnimationBuilder<double>(
        tween: Tween(end: slot * (index + 0.5) - _width / 2),
        duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
        curve: AppMotion.move,
        builder: (context, left, child) => Padding(
          padding: EdgeInsets.only(left: left),
          child: child,
        ),
        child: const Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: _width,
            height: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
              ),
            ),
          ),
        ),
      );
    },
  );
}
