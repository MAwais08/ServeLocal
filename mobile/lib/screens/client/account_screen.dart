import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// 06 — Account / Client dashboard.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final session = context.watch<SessionState>();
    final avatarBytes = draft.avatarBytes ?? session.avatarBytes;
    final avatarUrl = session.user?.avatarUrl;

    final name = session.user?.name ?? '';
    final email = session.user?.email ?? '';
    final bookingsCount = context.watch<BookingController>().bookings.length;
    final pastOrdersCount = context.watch<BookingController>().pastBookings.length;
    final favCount = context.watch<CatalogController>().favouritesCount;
    final addressCount = context.watch<AddressController>().addresses.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.read<AddressController>().ensureLoaded();
    });
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.inkHeaderGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
                    child: CustomPaint(
                      painter: const SLDottedTexturePainter(),
                      child: Padding(
                        padding:
                            EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 16, 22, 48),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              alignment: Alignment.center,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white.withValues(alpha: .4), width: 2),
                              ),
                              child: avatarBytes != null
                                  ? Image.memory(
                                      avatarBytes,
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.cover,
                                    )
                                  : (avatarUrl != null && avatarUrl.isNotEmpty)
                                      ? Image.network(
                                          avatarUrl,
                                          width: 60,
                                          height: 60,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Text(session.clientInitials, style: SL.sora(19, color: Colors.white)),
                                        )
                                      : Text(session.clientInitials, style: SL.sora(19, color: Colors.white)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name,
                                      style: SL.sora(19, color: Colors.white, spacing: -.3),
                                      overflow: TextOverflow.ellipsis),
                                  Text(email,
                                      style: SL.manrope(12.5, color: Colors.white.withValues(alpha: .8)),
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pushNamed(context, Routes.editProfile),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text('Edit',
                                    style: SL.manrope(12, weight: FontWeight.w800, color: Colors.white)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: SLCard(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shadow: SL.floatShadow,
                      child: Row(
                        children: [
                          SLStatCell('$bookingsCount', 'Bookings'),
                          SLStatCell('$favCount', 'Favourites'),
                          const SLStatCell(r'$0', 'Fees paid', valueColor: SL.green, divider: false),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SLSectionLabel('Upcoming booking'),
                      const SizedBox(height: 10),
                      Builder(builder: (context) {
                        final upcoming = context.watch<BookingController>().upcoming;
                        final b = upcoming.isNotEmpty ? upcoming.first : null;
                        return SLCard(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                          onTap: b == null
                              ? () => Navigator.pushNamed(context, Routes.bookings)
                              : () {
                                  context.read<BookingController>().select(b);
                                  Navigator.pushNamed(context, Routes.bookingDetail);
                                },
                          child: Row(
                            children: [
                              SLAvatar(b?.pro.initials ?? '+',
                                  gradient: b?.pro.gradient ?? SL.avatarTeal, size: 44),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(b?.pro.name ?? 'No upcoming bookings',
                                        style: SL.manrope(13.5, weight: FontWeight.w800)),
                                    Text(
                                        b == null
                                            ? 'Tap to find a pro near you'
                                            : '${b.service} · ${b.dateLabel} · ${b.timeLabel}',
                                        style: SL.manrope(12, color: SL.muted),
                                        overflow: TextOverflow.ellipsis),
                                  ],
                                ),
                              ),
                              if (b != null)
                                b.status == BookingStatus.confirmed
                                    ? const SLStatusBadge.confirmed()
                                    : const SLStatusBadge.pending(),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 20),
                      const SLSectionLabel('My activity'),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: SL.cardShadow,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _row(context, Icons.receipt_long_outlined, 'Past Orders',
                                '$pastOrdersCount', Routes.bookings),
                            _row(context, Icons.favorite_border_rounded, 'Favourite Workers',
                                '$favCount', Routes.favourites),
                            _row(context, Icons.description_outlined, 'My Job Posts',
                                '${context.watch<JobController>().posts.length}', Routes.bookings,
                                arguments: const {'segment': 'jobPosts'}),
                            _row(context, Icons.location_on_outlined, 'Saved Addresses',
                                '$addressCount', Routes.savedAddresses),
                            _row(context, Icons.star_border_rounded, 'My Reviews', '',
                                Routes.clientReviews),
                            _row(context, Icons.notifications_none_rounded, 'Notifications',
                                '', Routes.notifications),
                            _row(context, Icons.settings_outlined, 'Settings', '', Routes.settings),
                            _row(context, Icons.support_agent_rounded, 'Help & Support', '',
                                Routes.support,
                                divider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: GestureDetector(
                          onTap: () async {
                            context.read<BookingController>().clear();
                            await context.read<SessionState>().signOut();
                            if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, Routes.splash, (route) => false);
                          },
                          child: Text('Log out',
                              style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.red)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.account),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String badge, String? route,
      {bool divider = true, Map<String, dynamic>? arguments}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: route == null
          ? () => slSnack(context, '$label — coming soon')
          : () => Navigator.pushNamed(context, route, arguments: arguments),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: SL.teal),
            ),
            const SizedBox(width: 13),
            Expanded(child: Text(label, style: SL.manrope(13.5, weight: FontWeight.w700))),
            if (badge.isNotEmpty)
              Text(badge, style: SL.manrope(12, weight: FontWeight.w700, color: SL.hint)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 17, color: SL.faint),
          ],
        ),
      ),
    );
  }
}
