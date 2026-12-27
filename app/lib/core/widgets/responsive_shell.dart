import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tailor_widgets.dart';

class NavDestinationItem {
  const NavDestinationItem({
    required this.label,
    this.icon,
    this.selectedIcon,
    this.iconWidget,
    this.selectedIconWidget,
  }) : assert(
          (icon != null && selectedIcon != null) ||
              (iconWidget != null && selectedIconWidget != null),
        );

  final String label;
  final IconData? icon;
  final IconData? selectedIcon;
  final Widget? iconWidget;
  final Widget? selectedIconWidget;
}

/// Responsive navigation shell:
/// - Bottom NavigationBar on mobile (< 840px)
/// - Persistent left sidebar on web / tablet (>= 840px)
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.destinations,
    required this.body,
    this.title = 'ThaiyalSync',
    this.isTamil = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<NavDestinationItem> destinations;
  final Widget body;
  final String title;
  final bool isTamil;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final safeIndex =
        destinations.isEmpty ? 0 : selectedIndex.clamp(0, destinations.length - 1);

    if (!isWide) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: body,
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarTheme.of(context).copyWith(
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 10.5,
                letterSpacing: -0.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? AppColors.maroon : AppColors.textSecondary,
                overflow: TextOverflow.ellipsis,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: safeIndex,
            onDestinationSelected: onSelect,
            destinations: destinations
                .map(
                  (d) => NavigationDestination(
                    icon: d.iconWidget ?? Icon(d.icon),
                    selectedIcon: d.selectedIconWidget ?? Icon(d.selectedIcon),
                    label: d.label,
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 256,
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: AppColors.border)),
            ),
            child: Material(
              color: AppColors.surface,
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: BrandWordmark(
                        isTamil: isTamil,
                        titleSize: 19,
                        showTagline: false,
                      ),
                    ),
                    const MeasuringTapeRule(height: 8),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.builder(
                        itemCount: destinations.length,
                        itemBuilder: (context, index) {
                          final item = destinations[index];
                          final selected = index == safeIndex;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            child: ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              selected: selected,
                              selectedTileColor: AppColors.maroonTint,
                              leading: selected
                                  ? (item.selectedIconWidget ??
                                      Icon(
                                        item.selectedIcon,
                                        color: AppColors.maroon,
                                      ))
                                  : (item.iconWidget ??
                                      Icon(
                                        item.icon,
                                        color: AppColors.textSecondary,
                                      )),
                              title: Text(
                                item.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected
                                      ? AppColors.maroon
                                      : AppColors.textPrimary,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                              onTap: () => onSelect(index),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                AppBar(
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
