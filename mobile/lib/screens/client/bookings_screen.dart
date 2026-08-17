import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';
import 'client_jobs_screen.dart';
import 'my_bookings_screen.dart';

enum BookingsSegment { bookings, jobPosts }

/// One home for everything a client has booked or posted — the "Bookings"
/// bottom-nav tab from the Discover & Bookings redesign. Merges the former
/// standalone My Bookings screen and My Jobs tab into two segments so
/// gig-bookings and job-post offers no longer live on disconnected tabs.
class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  BookingsSegment _segment = BookingsSegment.bookings;
  BookingTab _bookingsTab = BookingTab.upcoming;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BookingController>().loadBookings();
      context.read<JobController>().loadMyJobPosts();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['segment'] == 'jobPosts') {
        _segment = BookingsSegment.jobPosts;
      }
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingsCount = context.watch<BookingController>().upcoming.length;
    final jobPostsCount = context.watch<JobController>().posts.length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Stack(
          children: [
            Column(
              children: [
                _header(context, bookingsCount, jobPostsCount),
                Expanded(
                  child: _segment == BookingsSegment.bookings
                      ? MyBookingsList(tab: _bookingsTab)
                      : const JobPostsList(),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.bookings),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, int bookingsCount, int jobPostsCount) {
    final isBookings = _segment == BookingsSegment.bookings;
    return Container(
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
            padding: EdgeInsets.fromLTRB(
              22,
              MediaQuery.paddingOf(context).top + 12,
              22,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (Navigator.canPop(context)) ...[
                      const SLBackButton(),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bookings', style: SL.pageTitle()),
                          const SizedBox(height: 4),
                          Text(
                            isBookings
                                ? "Everything you've booked or posted, in one place"
                                : "Track status & offers on jobs you've posted",
                            style: SL.manrope(
                              12.5,
                              color: Colors.white.withValues(alpha: .75),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _segmentButton(
                          icon: Icons.event_available_rounded,
                          label: 'Bookings',
                          badge: '$bookingsCount',
                          selected: isBookings,
                          selectedColor: SL.tealDeep,
                          onTap: () => setState(
                            () => _segment = BookingsSegment.bookings,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _segmentButton(
                          icon: Icons.post_add_rounded,
                          label: 'Job Posts',
                          badge: '$jobPostsCount',
                          selected: !isBookings,
                          selectedColor: SL.coralDark,
                          onTap: () => setState(
                            () => _segment = BookingsSegment.jobPosts,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isBookings) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      SLHeaderPill(
                        'Upcoming',
                        selected: _bookingsTab == BookingTab.upcoming,
                        onTap: () =>
                            setState(() => _bookingsTab = BookingTab.upcoming),
                      ),
                      const SizedBox(width: 8),
                      SLHeaderPill(
                        'Past',
                        selected: _bookingsTab == BookingTab.past,
                        onTap: () =>
                            setState(() => _bookingsTab = BookingTab.past),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segmentButton({
    required IconData icon,
    required String label,
    required String badge,
    required bool selected,
    required Color selectedColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? selectedColor
                  : Colors.white.withValues(alpha: .7),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: SL.sora(
                12.5,
                weight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? SL.ink : Colors.white.withValues(alpha: .75),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? selectedColor.withValues(alpha: .12)
                    : Colors.white.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                badge,
                style: SL.manrope(
                  10.5,
                  weight: FontWeight.w800,
                  color: selected ? selectedColor : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
