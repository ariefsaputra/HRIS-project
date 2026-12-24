import 'package:material_ui/material_ui.dart';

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
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onItemSelected,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFDCE9E2),
      elevation: 8,
      destinations: items.map((item) {
        return NavigationDestination(
          icon: Icon(item.icon),
          selectedIcon: Icon(item.activeIcon, color: const Color(0xFF174E40)),
          label: item.label,
        );
      }).toList(),
    );
  }
}
