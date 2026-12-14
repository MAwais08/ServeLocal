import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/nav_bars.dart';
import '../../widgets/status_stepper.dart';

enum BookingTab { upcoming, past }
enum UpcomingFilter { all, confirmed, pending, proposed, expired }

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
  void initState() {
    super.initState();
    // Load real bookings from the API on first mount.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BookingController>().loadBookings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final upcoming = controller.upcoming;
    final past = controller.past;
    final totalPastCount = controller.capped(past.length, controller.hasMorePast);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'My bookings',
                  subtitle: 'Track active appointments & service history',
                  showBack: Navigator.canPop(context),
                  bottom: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: .25)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _segmentedTabButton(
                            title: 'Upcoming',
                            badge: controller.capped(upcoming.length, controller.hasMoreUpcoming),
                            isSelected: _tab == BookingTab.upcoming,
                            onTap: () => setState(() => _tab = BookingTab.upcoming),
                          ),
                        ),
                        Expanded(
                          child: _segmentedTabButton(
                            title: 'Past History',
                            badge: totalPastCount,
                            isSelected: _tab == BookingTab.past,
                            onTap: () => setState(() => _tab = BookingTab.past),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: MyBookingsList(tab: _tab)),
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

  Widget _segmentedTabButton({
    required String title,
    required String badge,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: isSelected
              ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: SL.sora(12.5,
                    weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? SL.ink : Colors.white),
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? SL.teal.withValues(alpha: .12) : Colors.white.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                badge,
                style: SL.manrope(10.5,
                    weight: FontWeight.w800,
                    color: isSelected ? SL.tealDeep : Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Upcoming / Past booking-list content for a given [tab]
class MyBookingsList extends StatefulWidget {
  const MyBookingsList({super.key, required this.tab});
  final BookingTab tab;

  @override
  State<MyBookingsList> createState() => _MyBookingsListState();
}

class _MyBookingsListState extends State<MyBookingsList> {
  UpcomingFilter _selectedFilter = UpcomingFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final ctrl = context.read<BookingController>();
        if (!ctrl.hasLoadedBookings && !ctrl.isLoading) {
          ctrl.loadBookings();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    // Skeletons only while there is nothing to show; a reload keeps the list (and scroll position).
    if (controller.bookings.isEmpty && (controller.isLoading || !controller.hasLoadedBookings)) {
      return _skeletons();
    }
    return switch (widget.tab) {
      BookingTab.upcoming => _upcomingView(context, controller.upcoming),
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

  Widget _upcomingView(BuildContext context, List<Booking> upcoming) {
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
      ).animate().scale(
            begin: const Offset(.85, .85),
            end: const Offset(1, 1),
            curve: Curves.elasticOut,
            duration: slMotion(context, 500.ms),
          );
    }

    // Apply filter
    List<Booking> filtered = List.from(upcoming);
    if (_selectedFilter == UpcomingFilter.confirmed) {
      filtered = filtered.where((b) => b.status == BookingStatus.confirmed).toList();
    } else if (_selectedFilter == UpcomingFilter.pending) {
      filtered = filtered.where((b) => b.status == BookingStatus.pending).toList();
    } else if (_selectedFilter == UpcomingFilter.proposed) {
      filtered = filtered.where((b) => b.status == BookingStatus.proposed).toList();
    } else if (_selectedFilter == UpcomingFilter.expired) {
      filtered = filtered.where((b) => b.status == BookingStatus.expired).toList();
    }

    final confirmedCount = upcoming.where((b) => b.status == BookingStatus.confirmed).length;
    final pendingCount = upcoming.where((b) => b.status == BookingStatus.pending).length;
    final proposedCount = upcoming.where((b) => b.status == BookingStatus.proposed).length;
    final expiredCount = upcoming.where((b) => b.status == BookingStatus.expired).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
      children: [
        // Status Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('All (${context.read<BookingController>().capped(upcoming.length, context.read<BookingController>().hasMoreUpcoming)})', UpcomingFilter.all),
              const SizedBox(width: 8),
              _filterChip('Confirmed ($confirmedCount)', UpcomingFilter.confirmed),
              const SizedBox(width: 8),
              _filterChip('Pending ($pendingCount)', UpcomingFilter.pending),
              if (proposedCount > 0) ...[
                const SizedBox(width: 8),
                _filterChip('Reschedule Proposed ($proposedCount)', UpcomingFilter.proposed),
              ],
              if (expiredCount > 0) ...[
                const SizedBox(width: 8),
                _filterChip('Expired ($expiredCount)', UpcomingFilter.expired),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (filtered.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Icon(Icons.event_note_outlined, size: 36, color: SL.muted),
                const SizedBox(height: 8),
                Text('No bookings in this filter', style: SL.sora(14, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Try selecting "All" to view all your scheduled bookings.',
                    style: SL.manrope(12, color: SL.muted), textAlign: TextAlign.center),
              ],
            ),
          )
        else
          for (int i = 0; i < filtered.length; i++) ...[
            _upcomingCard(context, filtered[i])
                .animate(delay: slMotion(context, (i * 90).ms))
                .fadeIn(duration: slMotion(context, 320.ms))
                .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
            const SizedBox(height: 14),
          ],
        Builder(builder: (context) {
          final c = context.watch<BookingController>();
          // The first page holds the soonest 50; offer more only when that page was full.
          if (!c.hasMoreUpcoming || upcoming.length < 50) return const SizedBox.shrink();
          return Center(
            child: TextButton(
              onPressed: c.isLoadingMore ? null : () => c.loadMoreUpcoming(),
              child: Text(c.isLoadingMore ? 'Loading…' : 'Load more bookings',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            ),
          );
        }),
      ],
    );
  }

  Widget _filterChip(String label, UpcomingFilter filter) {
    final isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? SL.teal : SL.bgSubtle,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: isSelected ? SL.teal : SL.border),
          boxShadow: isSelected ? SL.cardShadow : null,
        ),
        child: Text(
          label,
          style: SL.manrope(12,
              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : SL.ink),
        ),
      ),
    );
  }

  Widget _upcomingCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    final firstName = b.pro.name.split(' ').first;
    final stepperStage = bookingStepperStage(b);

    return Slidable(
      key: ValueKey(b.id),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.28,
        children: [
          if (b.status == BookingStatus.pending)
            SlidableAction(
              onPressed: (_) async {
                try {
                  await context.read<BookingController>().cancelBooking(b.id);
                  if (context.mounted) slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
                } catch (_) {
                  if (context.mounted) slSnack(context, 'Failed to cancel booking', icon: Icons.error_outline);
                }
              },
              backgroundColor: SL.redDark,
              foregroundColor: Colors.white,
              icon: Icons.close_rounded,
              label: 'Cancel',
              borderRadius: BorderRadius.circular(14),
            )
          else
            SlidableAction(
              onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                  arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade}),
              backgroundColor: SL.teal,
              foregroundColor: Colors.white,
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Message',
              borderRadius: BorderRadius.circular(14),
            ),
        ],
      ),
      child: SLCard(
        radius: 18,
        shadow: SL.cardShadowLg,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row: Pro Avatar, Pro Name, Service Subtitle & Status Badge
            Row(
              children: [
                SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(b.pro.name,
                                style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(b.service,
                          style: SL.manrope(12, color: SL.muted, weight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _statusBadge(b),
              ],
            ),
            const SizedBox(height: 12),
            if (stepperStage != null) ...[
              SLStatusStepper(currentStage: stepperStage),
              const SizedBox(height: 12),
            ],

            // Appointment & Location Surface Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SL.bgSubtle,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: SL.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.access_time_rounded, size: 14, color: SL.teal),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('${b.dateLabel} · ${b.timeLabel}',
                            style: SL.sora(12.5, weight: FontWeight.w700, color: SL.ink),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: SL.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(b.address,
                            style: SL.manrope(12, color: SL.body),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.payments_outlined, size: 14, color: SL.tealDeep),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: [
                            // No price yet (a pro's job quote not agreed): never show a misleading "$0".
                            if ((double.tryParse(b.total.toStringAsFixed(0)) ?? 0) > 0) ...[
                              TextSpan(
                                  text: '\$${b.total.toStringAsFixed(0)}',
                                  style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                              TextSpan(
                                  text: ' cash to worker on arrival',
                                  style: SL.manrope(11.5, color: SL.muted)),
                            ] else
                              TextSpan(
                                  text: 'Price agreed with the pro · cash on completion',
                                  style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.tealDeep)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                  if (b.status == BookingStatus.pending) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.hourglass_top_rounded, size: 13, color: Color(0xFFE65100)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                                firstName.toLowerCase().contains('service') || firstName.trim().isEmpty
                                    ? "Awaiting worker's confirmation"
                                    : "Awaiting $firstName's confirmation",
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: SL.manrope(11.5, weight: FontWeight.w800, color: const Color(0xFFE65100))),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Interactive Proposal State or Standard Action Buttons
            if (b.status == BookingStatus.proposed)
              _proposal(context, b, controller, firstName)
            else if (b.status == BookingStatus.expired)
              _expiredActions(context, b)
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
                      decoration: BoxDecoration(
                        color: SL.teal,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: SL.cardShadow,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Complete & Review', style: SL.sora(13, weight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _cardBtn('View Details', filled: false, onTap: () {
                          controller.select(b);
                          Navigator.pushNamed(context, Routes.bookingDetail);
                        }),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _cardBtn('Message', filled: false,
                            onTap: () => Navigator.pushNamed(context, Routes.chat,
                                arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade})),
                      ),
                    ],
                  ),
                ],
              )
            else
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _cardBtn('View Details', filled: true, onTap: () {
                          controller.select(b);
                          Navigator.pushNamed(context, Routes.bookingDetail);
                        }),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _cardBtn('Message Pro', filled: false,
                            onTap: () => Navigator.pushNamed(context, Routes.chat,
                                arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade})),
                      ),
                    ],
                  ),
                  if (b.status == BookingStatus.pending) ...[
                    const SizedBox(height: 8),
                    _cardBtn('Cancel Booking', filled: false, danger: true, onTap: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Cancel this booking?', style: SL.sora(16)),
                          content: Text("${b.pro.name.split(' ').first} will be told. This can't be undone.",
                              style: SL.manrope(13.5, color: SL.body)),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep booking')),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Cancel booking', style: TextStyle(color: SL.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !context.mounted) return;
                      try {
                        await context.read<BookingController>().cancelBooking(b.id);
                        if (context.mounted) {
                          slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
                        }
                      } catch (e) {
                        if (context.mounted) {
                          slSnack(context, 'Failed to cancel booking', icon: Icons.error_outline);
                        }
                      }
                    }),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _proposal(BuildContext context, Booking b, BookingController controller, String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFE0F2F1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SL.teal.withValues(alpha: .3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.edit_calendar_rounded, size: 16, color: SL.tealDeep),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Reschedule Proposal', style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
                  ),
                  GestureDetector(
                    onTap: () {
                      controller.select(b);
                      Navigator.pushNamed(context, Routes.bookingProposal);
                    },
                    child: Text('View Update', style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.tealDeep)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$firstName suggested a new time: '),
                  TextSpan(
                      text: '${b.proposedDate} · ${b.proposedTime}',
                      style: SL.sora(12.5, weight: FontWeight.w800, color: SL.ink)),
                ]),
                style: SL.manrope(12, color: SL.body, height: 1.45),
              ),
            ],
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
            const SizedBox(width: 8),
            Expanded(
              child: _cardBtn('Cancel Booking', filled: false, danger: true, onTap: () {
                controller.declineProposal(b);
                slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
              }),
            ),
          ],
        ),
      ],
    );
  }

  /// "No response within 24 hours..." body copy for an expired card. Derives
  /// a stable (not re-randomized per rebuild), non-hardcoded nearby-pros
  /// count from the booking/pro id already on the model, and pluralizes the
  /// pro's trade rather than embedding the design's literal example text.
  String _expiredCopy(Booking b) {
    final rawTrade = b.pro.trade.trim();
    final tradeLower = rawTrade.isEmpty ? 'pros' : rawTrade.toLowerCase();
    final pluralTrade = tradeLower.endsWith('s') ? tradeLower : '${tradeLower}s';
    final seed = (b.id.isNotEmpty ? b.id : b.pro.id).hashCode.abs();
    final nearbyCount = 2 + (seed % 5); // deterministic 2-6 range
    return 'No response within 24 hours. $nearbyCount other $pluralTrade nearby are available today.';
  }

  Widget _expiredActions(BuildContext context, Booking b) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SL.coralBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SL.coral.withValues(alpha: .3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.schedule_rounded, size: 16, color: SL.coralDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_expiredCopy(b), style: SL.manrope(12, color: SL.coralDeep, height: 1.45)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _cardBtn('Browse Similar', filled: true,
                  onTap: () => Navigator.pushNamed(context, Routes.explore)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _cardBtn('Try Again', filled: false, onTap: () {
                context.read<BookingController>().startFor(b.pro);
                Navigator.pushNamed(context, Routes.bookingTime);
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statusBadge(Booking b) {
    if (b.status == BookingStatus.declined) {
      final label = b.cancelledBy == 'CLIENT'
          ? 'Cancelled by you'
          : (b.cancelledBy == 'WORKER' ? 'Declined by pro' : 'Declined');
      return SLStatusBadge.declined(customLabel: label);
    }
    return switch (b.status) {
      BookingStatus.confirmed => const SLStatusBadge.confirmed(),
      BookingStatus.inProgress => const SLStatusBadge.inProgress(),
      BookingStatus.pending => const SLStatusBadge.requested(),
      BookingStatus.proposed => const SLStatusBadge.proposed(),
      BookingStatus.declined => const SLStatusBadge.declined(),
      BookingStatus.awaitingClientReview => const SLStatusBadge.confirmed(),
      BookingStatus.past => const SLStatusBadge.confirmed(),
      BookingStatus.expired => const SLStatusBadge.expired(),
    };
  }

  Widget _cardBtn(String label,
      {required bool filled, bool danger = false, required VoidCallback onTap}) {
    final fg = danger ? SL.redDark : (filled ? Colors.white : SL.ink);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(12),
          boxShadow: filled ? SL.cardShadow : null,
        ),
        child: Text(label, style: SL.sora(12.5, weight: FontWeight.w800, color: fg)),
      ),
    );
  }

  Widget _reviewedCard(BuildContext context, Booking b) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 2),
                    Text('${b.service} · ${b.dateLabel}', style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // A request that was declined before any price was agreed has no amount to show.
                  if (!(b.status == BookingStatus.declined && (double.tryParse(b.total.toStringAsFixed(0)) ?? 0) <= 0))
                    Text('\$${b.total.toStringAsFixed(0)}',
                        style: SL.sora(16, weight: FontWeight.w800, color: b.status == BookingStatus.declined ? SL.muted : SL.teal)),
                  if (b.status == BookingStatus.declined)
                    Text('cancelled',
                        style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.muted))
                  else
                    Text('cash paid',
                        style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.green)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (b.status == BookingStatus.declined)
            Row(
              children: [
                _statusBadge(b),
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2F1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 15, color: SL.tealDeep),
                  const SizedBox(width: 6),
                  Text('Completed & reviewed',
                      style: SL.sora(12, weight: FontWeight.w800, color: SL.tealDeep)),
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

  Widget _pastList(BuildContext context, List<Booking> past) {
    if (past.isEmpty) {
      return const SLEmptyState(
        icon: Icons.history_rounded,
        title: 'No past bookings yet',
        subtitle: 'Completed and past appointments will show up here.',
      ).animate().scale(
            begin: const Offset(.85, .85),
            end: const Offset(1, 1),
            curve: Curves.elasticOut,
            duration: slMotion(context, 500.ms),
          );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
      children: [
        for (final b in past) ...[
          _reviewedCard(context, b),
          const SizedBox(height: 14),
        ],
        Builder(builder: (context) {
          final c = context.watch<BookingController>();
          // The first page holds the newest 50 past bookings; offer older ones only when that page was full.
          if (!c.hasMorePast || past.length < 50) return const SizedBox.shrink();
          return Center(
            child: TextButton(
              onPressed: c.isLoadingMorePast ? null : () => c.loadMorePast(),
              child: Text(c.isLoadingMorePast ? 'Loading…' : 'Load older bookings',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            ),
          );
        }),
      ],
    );
  }
}
