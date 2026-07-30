import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

enum BookingTab { upcoming, postedJobs, past }

/// P — My Bookings (interactive tabs). Hosts [MyBookingsList] with its own
/// header/tab-pills and bottom nav for the standalone route.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  BookingTab _tab = BookingTab.upcoming;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final jobController = context.watch<JobController>();
    final upcoming = controller.upcoming;
    final past = controller.past;
    final posts = jobController.posts;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'My bookings',
                  showBack: Navigator.canPop(context),
                  bottom: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        SLHeaderPill('Upcoming (${upcoming.length})',
                            selected: _tab == BookingTab.upcoming,
                            onTap: () => setState(() => _tab = BookingTab.upcoming)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Posted Jobs (${posts.length})',
                            selected: _tab == BookingTab.postedJobs,
                            onTap: () => setState(() => _tab = BookingTab.postedJobs)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Past (${past.length + MockData.pastBookings.length})',
                            selected: _tab == BookingTab.past,
                            onTap: () => setState(() => _tab = BookingTab.past)),
                      ],
                    ),
                  ),
                ),
                Expanded(child: MyBookingsList(tab: _tab)),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.jobs),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Upcoming / Posted Jobs / Past booking-list content for a given [tab]
/// — shared by [MyBookingsScreen]'s standalone route and ExploreScreen's
/// "My Bookings" tab, so there is exactly one implementation of these lists,
/// not two. Each host supplies its own header/tab-pills/nav chrome and just
/// tells this widget which [tab] is selected.
class MyBookingsList extends StatefulWidget {
  const MyBookingsList({super.key, required this.tab});
  final BookingTab tab;

  @override
  State<MyBookingsList> createState() => _MyBookingsListState();
}

class _MyBookingsListState extends State<MyBookingsList> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // Brief simulated fetch so the skeleton loaders are visible on first open.
    Future<void>.delayed(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final jobController = context.watch<JobController>();
    if (_loading) return _skeletons();
    return switch (widget.tab) {
      BookingTab.upcoming => _upcomingList(context, controller.upcoming),
      BookingTab.postedJobs => _postedJobsList(context, jobController.posts),
      BookingTab.past => _pastList(context, controller.past),
    };
  }

  Widget _skeletons() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: const [
        SLSkeletonCard(),
        SizedBox(height: 12),
        SLSkeletonCard(),
        SizedBox(height: 12),
        SLSkeletonCard(),
      ],
    );
  }

  Widget _upcomingList(BuildContext context, List<Booking> upcoming) {
    if (upcoming.isEmpty) {
      return SLEmptyState(
        icon: Icons.event_available_outlined,
        title: 'No upcoming bookings',
        subtitle: 'Book a trusted local pro and your appointments will show up here.',
        action: SizedBox(
          width: 190,
          child: SLPrimaryButton('Explore pros',
              onTap: () => Navigator.pushNamed(context, Routes.explore)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      itemCount: upcoming.length,
      separatorBuilder: (_, index) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _upcomingCard(context, upcoming[i]),
    );
  }

  Widget _upcomingCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    final firstName = b.pro.name.split(' ').first;
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text(b.service, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              _statusBadge(b.status),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${b.dateLabel} · ${b.timeLabel}',
                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label)),
                const SizedBox(height: 4),
                Text(b.address, style: SL.manrope(12.5, color: SL.body)),
                if (b.status == BookingStatus.pending) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 12, color: SL.amber),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text("Awaiting $firstName's confirmation",
                            overflow: TextOverflow.ellipsis,
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.amber)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (b.status == BookingStatus.proposed)
            _proposal(context, b, controller, firstName)
          else if (b.status == BookingStatus.awaitingClientReview)
            Column(
              children: [
                GestureDetector(
                  onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.review);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(11)),
                    child: Text('✓ Complete & Review', style: SL.sora(13, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _cardBtn('View Details', filled: false, onTap: () {
                        controller.select(b);
                        Navigator.pushNamed(context, Routes.bookingDetail);
                      }),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _cardBtn('Message', filled: false,
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'partner': b.pro.name})),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _cardBtn('View Details', filled: true, onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.bookingDetail);
                  }),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _cardBtn('Message', filled: false,
                      onTap: () => Navigator.pushNamed(context, Routes.chat,
                          arguments: {'partner': b.pro.name})),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _proposal(BuildContext context, Booking b, BookingController controller, String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SL.teal.withValues(alpha: .25)),
          ),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$firstName suggested a new time: '),
              TextSpan(
                  text: '${b.proposedDate} · ${b.proposedTime}',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealText)),
            ]),
            style: SL.manrope(12, color: SL.body, height: 1.5),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _cardBtn('Accept new time', filled: true, onTap: () {
                controller.acceptProposal(b);
                slSnack(context, 'Booking confirmed for ${b.timeLabel}');
              }),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _cardBtn('Decline', filled: false, danger: true, onTap: () {
                controller.declineProposal(b);
                slSnack(context, 'Proposed time declined', icon: Icons.cancel_outlined);
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statusBadge(BookingStatus s) => switch (s) {
        BookingStatus.confirmed => const SLStatusBadge.confirmed(),
        BookingStatus.pending => const SLStatusBadge.requested(),
        BookingStatus.proposed => const SLStatusBadge.proposed(),
        BookingStatus.declined => const SLStatusBadge.declined(),
        BookingStatus.awaitingClientReview => const SLStatusBadge.confirmed(),
        BookingStatus.past => const SLStatusBadge.confirmed(),
      };

  Widget _cardBtn(String label,
      {required bool filled, bool danger = false, required VoidCallback onTap}) {
    final fg = danger ? SL.redDark : (filled ? Colors.white : SL.label);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label, style: SL.sora(13, color: fg)),
      ),
    );
  }

  Widget _reviewedCard(BuildContext context, Booking b) {
    return SLCard(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text('${b.service} · ${b.dateLabel}', style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('\$${b.total.toStringAsFixed(0)}', style: SL.sora(14, weight: FontWeight.w800)),
                  Text('cash paid',
                      style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (b.status == BookingStatus.declined)
            Row(
              children: [
                _statusBadge(b.status),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('This booking was cancelled',
                      style: SL.manrope(12, color: SL.hint)),
                ),
              ],
            )
          else if (b.reviewed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 14, color: SL.teal),
                  const SizedBox(width: 6),
                  Text('Completed & reviewed',
                      style: SL.manrope(12, weight: FontWeight.w700, color: SL.tealText)),
                ],
              ),
            )
          else
            _cardBtn('Leave Review', filled: true, onTap: () {
              context.read<BookingController>().select(b);
              Navigator.pushNamed(context, Routes.review);
            }),
        ],
      ),
    );
  }

  Widget _postedJobsList(BuildContext context, List<JobPost> posts) {
    if (posts.isEmpty) {
      return SLEmptyState(
        icon: Icons.post_add_rounded,
        title: 'No active job posts',
        subtitle: 'Need help with a job? Post a job to receive direct cash offers from verified pros.',
        action: SizedBox(
          width: 190,
          child: SLPrimaryButton('+ Post a job',
              onTap: () => Navigator.pushNamed(context, Routes.postJob)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, Routes.postJob),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.2),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: SL.teal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_rounded, size: 22, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Post a new job', style: SL.manrope(14, weight: FontWeight.w800)),
                      Text('Describe what you need fixed to get instant offers',
                          style: SL.manrope(12, color: SL.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: SL.teal),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: const SLSectionLabel('Active job postings')),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, Routes.clientJobs),
              child: Text('View Dashboard →',
                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final job in posts) ...[
          SLCard(
            radius: 18,
            onTap: () => Navigator.pushNamed(context, Routes.clientJobs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(job.title, style: SL.sora(15, weight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text('${job.category} · ${job.location}',
                              style: SL.manrope(12, color: SL.muted)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: SL.green.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration:
                                const BoxDecoration(color: SL.green, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text('Active',
                              style: SL.manrope(11, weight: FontWeight.w800, color: SL.greenText)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (job.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    job.description,
                    style: SL.manrope(12.5, color: SL.label, height: 1.45),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: SL.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.payments_outlined, size: 16, color: SL.teal),
                      const SizedBox(width: 6),
                      Text(job.budget, style: SL.manrope(12.5, weight: FontWeight.w800)),
                      const Spacer(),
                      Text('${job.views} views · ', style: SL.manrope(11.5, color: SL.muted)),
                      Text('${job.offers} offers',
                          style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealText)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SLPrimaryButton(
                  'View ${job.offers} Pro Offers →',
                  onTap: () => Navigator.pushNamed(context, Routes.jobOffers),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _pastList(BuildContext context, List<Booking> past) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        for (final b in past) ...[
          _reviewedCard(context, b),
          const SizedBox(height: 12),
        ],
        for (final booking in MockData.pastBookings) ...[
          SLCard(
            radius: 18,
            child: Column(
              children: [
                Row(
                  children: [
                    SLAvatar(booking.initials, gradient: booking.gradient, size: 44),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(booking.name, style: SL.manrope(14, weight: FontWeight.w800)),
                          Text(booking.job, style: SL.manrope(12, color: SL.muted)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(booking.amount, style: SL.sora(14, weight: FontWeight.w800)),
                        Text('cash paid',
                            style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          final matches = MockData.pros.where((p) => p.name == booking.name);
                          if (matches.isNotEmpty) {
                            context.read<BookingController>().startFor(matches.first);
                          }
                          Navigator.pushNamed(context, Routes.bookingTime);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.teal, width: 1.4),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text('Book Again', style: SL.sora(12.5, color: SL.teal)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pushNamed(context, Routes.review),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.border, width: 1.4),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text('Leave Review', style: SL.sora(12.5, color: SL.label)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
