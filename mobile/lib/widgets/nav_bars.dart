import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_routes.dart';
import '../routes.dart';
import '../theme.dart';
import 'motion.dart';

enum ClientTab { home, explore, bookings, chats, account }

enum WorkerTab { dashboard, gigs, jobs, chats, profile }

/// Frosted midnight dock — client variant.
class ClientNavBar extends StatelessWidget {
  const ClientNavBar({super.key, required this.active});
  final ClientTab active;

  @override
  Widget build(BuildContext context) {
    return _FloatingNav(
      items: [
        _NavItem(Icons.home_outlined, Icons.home_rounded, 'Home', ClientTab.home == active, Routes.home),
        _NavItem(Icons.search_rounded, Icons.manage_search_rounded, 'Explore', ClientTab.explore == active, Routes.explore),
        _NavItem(Icons.calendar_month_rounded, Icons.event_available_rounded, 'Bookings', ClientTab.bookings == active, Routes.bookings),
        _NavItem(Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Chats', ClientTab.chats == active, Routes.messages),
        _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Account', ClientTab.account == active, Routes.account),
      ],
    );
  }
}

/// Frosted midnight dock — worker variant.
class WorkerNavBar extends StatelessWidget {
  const WorkerNavBar({super.key, required this.active});
  final WorkerTab active;

  @override
  Widget build(BuildContext context) {
    return _FloatingNav(
      items: [
        _NavItem(Icons.dashboard_outlined, Icons.dashboard_rounded, 'Dashboard', WorkerTab.dashboard == active, Routes.workerDashboard),
        _NavItem(Icons.storefront_outlined, Icons.storefront_rounded, 'My Gigs', WorkerTab.gigs == active, Routes.servicesPricing),
        _NavItem(Icons.work_outline_rounded, Icons.work_rounded, 'Jobs', WorkerTab.jobs == active, Routes.workerJobs),
        _NavItem(Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Chats', WorkerTab.chats == active, Routes.messages),
        _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profile', WorkerTab.profile == active, Routes.workerProfile),
      ],
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label, this.active, this.route);
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final String route;
}

/// A translucent navy bar (blurred glass over the screen) with a hairline highlight.
/// Five equal slots; the active slot carries a glowing teal capsule and a filled icon.
/// Tabs are separate routes, so the capsule eases in when the new tab's bar mounts.
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.items});
  final List<_NavItem> items;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(26);
    // Five labels share one row, so the bar's text may grow only a little with the system font size.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 14),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: SL.navShadow),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [SL.navy.withValues(alpha: .90), const Color(0xFF0B1419).withValues(alpha: .96)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: .09)),
              ),
              child: Row(
                children: [for (final item in items) Expanded(child: _NavSlot(item: item))],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({required this.item});
  final _NavItem item;

  @override
  Widget build(BuildContext context) {
    final active = item.active;
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active
            ? null
            : () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pushReplacement(fadeTabRoute(item.route));
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (active)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: slMotion(context, const Duration(milliseconds: 380)),
                  curve: Curves.easeOutBack,
                  builder: (context, t, child) => Transform.scale(
                    scale: .55 + .45 * t,
                    child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
                  ),
                  child: Container(
                    width: 50,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [SL.tealBright, SL.teal],
                      ),
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: [BoxShadow(color: SL.teal.withValues(alpha: .55), blurRadius: 16, spreadRadius: -2)],
                    ),
                    child: Icon(item.activeIcon, size: 19, color: Colors.white),
                  ),
                )
              else
                SizedBox(height: 30, child: Center(child: Icon(item.icon, size: 22, color: SL.navIdle))),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SL.manrope(10, weight: active ? FontWeight.w800 : FontWeight.w600, color: active ? Colors.white : SL.navIdle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
