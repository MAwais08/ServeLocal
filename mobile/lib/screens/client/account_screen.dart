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
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  @override
  void initState() {
    super.initState();
    // Once, not per build: a failed load (offline) must not retry in a loop.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AddressController>().ensureLoaded();
      // This screen shows booking and job-post totals, so it loads them itself rather than
      // relying on another tab having been opened first (otherwise they read as false zeros).
      final b = context.read<BookingController>();
      if (!b.hasLoadedBookings && !b.isLoading) b.loadBookings();
      final j = context.read<JobController>();
      if (!j.hasLoadedMyPosts && !j.isLoading) j.loadMyJobPosts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final session = context.watch<SessionState>();
    final avatarBytes = draft.avatarBytes ?? session.avatarBytes;
    final avatarUrl = session.user?.avatarUrl;

    final name = session.user?.name ?? '';
    final email = session.user?.email ?? '';
    final bc = context.watch<BookingController>();
    // A dash until the first load finishes, so a slow connection never shows false zeros.
    final bookingsCount = bc.hasLoadedBookings ? bc.capped(bc.bookings.length, bc.hasMoreUpcoming || bc.hasMorePast) : '–';
    final pastOrdersCount = bc.hasLoadedBookings ? bc.capped(bc.pastBookings.length, bc.hasMorePast) : '–';
    final favCount = context.watch<CatalogController>().favouritesCount;
    final addressCount = context.watch<AddressController>().addresses.length;
    final jobs = context.watch<JobController>();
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
                          SLStatCell(bookingsCount, 'Bookings'),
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
                              ? () => Navigator.pushNamed(context, Routes.explore)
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
                                    Text(b?.pro.name ?? (context.watch<BookingController>().hasLoadedBookings ? 'No upcoming bookings' : 'Loading…'),
                                        style: SL.manrope(13.5, weight: FontWeight.w800)),
                                    Text(
                                        b == null
                                            ? (context.watch<BookingController>().hasLoadedBookings ? 'Tap to find a pro near you' : ' ')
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
                                pastOrdersCount, Routes.bookings),
                            _row(context, Icons.favorite_border_rounded, 'Favourite Workers',
                                '$favCount', Routes.favourites),
                            _row(context, Icons.description_outlined, 'My Job Posts',
                                jobs.hasLoadedMyPosts ? '${jobs.posts.length}' : '–', Routes.bookings,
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
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
                                title: Text('Log out of ServLocal?', style: SL.sora(16, weight: FontWeight.w800)),
                                content: Text('You will need to sign back in to view your bookings and messages.',
                                    style: SL.manrope(13, color: SL.body, height: 1.5)),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: Text('Cancel', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: Text('Log out', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !context.mounted) return;
                            context.read<BookingController>().clear();
                            await context.read<SessionState>().signOut();
                            if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, Routes.splash, (route) => false);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                            child: Text('Log out',
                                style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.red)),
                          ),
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
