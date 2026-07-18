import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// The client tab bar from the approved design.
enum AppBottomNavTab { home, explore, messages, account }

extension AppBottomNavTabX on AppBottomNavTab {
  String get label => switch (this) {
        AppBottomNavTab.home => 'Home',
        AppBottomNavTab.explore => 'Explore',
        AppBottomNavTab.messages => 'Messages',
        AppBottomNavTab.account => 'Account',
      };

  IconData get icon => switch (this) {
        AppBottomNavTab.home => Icons.home_rounded,
        AppBottomNavTab.explore => Icons.search_rounded,
        AppBottomNavTab.messages => Icons.chat_bubble_outline_rounded,
        AppBottomNavTab.account => Icons.person_outline_rounded,
      };
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.current,
    required this.onSelect,
  });

  final AppBottomNavTab current;
  final ValueChanged<AppBottomNavTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final tab in AppBottomNavTab.values)
                _NavItem(
                  tab: tab,
                  selected: tab == current,
                  onTap: () => onSelect(tab),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final AppBottomNavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.teal : AppColors.textTertiary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tab.icon, size: 24, color: color),
            const SizedBox(height: AppSpacing.xs),
            Text(
              tab.label,
              style: AppTypography.labelSmall.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
