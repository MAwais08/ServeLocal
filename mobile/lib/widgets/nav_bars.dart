import 'package:flutter/material.dart';

import '../app_routes.dart';
import '../routes.dart';
import '../theme.dart';

enum ClientTab { home, explore, bookings, chats, account }

enum WorkerTab { home, jobs, chats, earnings, profile }

/// Floating dark navigation bar with a teal active pill — client variant.
class ClientNavBar extends StatelessWidget {
  const ClientNavBar({super.key, required this.active});
  final ClientTab active;

  @override
  Widget build(BuildContext context) {
    return _FloatingNav(
      items: [
        _NavItem(Icons.home_outlined, 'Home', ClientTab.home == active, Routes.home),
        _NavItem(Icons.search_rounded, 'Explore', ClientTab.explore == active, Routes.explore),
        _NavItem(Icons.calendar_today_outlined, 'Bookings', ClientTab.bookings == active,
            Routes.myBookings),
        _NavItem(Icons.chat_bubble_outline_rounded, 'Chats', ClientTab.chats == active,
            Routes.messages),
        _NavItem(Icons.person_outline_rounded, 'Account', ClientTab.account == active,
            Routes.account),
      ],
    );
  }
}

/// Floating dark navigation bar — worker variant.
class WorkerNavBar extends StatelessWidget {
  const WorkerNavBar({super.key, required this.active});
  final WorkerTab active;

  @override
  Widget build(BuildContext context) {
    return _FloatingNav(
      items: [
        _NavItem(Icons.home_outlined, 'Home', WorkerTab.home == active, Routes.workerDashboard),
        _NavItem(Icons.construction_outlined, 'Jobs', WorkerTab.jobs == active, Routes.workerJobs),
        _NavItem(Icons.chat_bubble_outline_rounded, 'Chats', WorkerTab.chats == active,
            Routes.messages),
        _NavItem(Icons.payments_outlined, 'Earnings', WorkerTab.earnings == active, Routes.earnings),
        _NavItem(Icons.person_outline_rounded, 'Profile', WorkerTab.profile == active,
            Routes.workerProfile),
      ],
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.label, this.active, this.route);
  final IconData icon;
  final String label;
  final bool active;
  final String route;
}

class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.items});
  final List<_NavItem> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.paddingOf(context).bottom + 18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: SL.navy,
          borderRadius: BorderRadius.circular(22),
          boxShadow: SL.navShadow,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (final item in items)
              item.active
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                      decoration: BoxDecoration(
                        color: SL.teal,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        children: [
                          Icon(item.icon, size: 17, color: Colors.white),
                          const SizedBox(width: 7),
                          Text(item.label,
                              style:
                                  SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    )
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pushReplacement(fadeTabRoute(item.route)),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(item.icon, size: 20, color: SL.navIdle),
                      ),
                    ),
          ],
        ),
      ),
    );
  }
}
