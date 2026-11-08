import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';
import '../../widgets/status_stepper.dart';

enum JobsSegment { bookings, jobBoard }
enum BookingStatusFilter { all, pending, confirmed, inProgress, completed, cancelled }

/// Worker · Combined Jobs & Bookings Screen (Design 1a Phone A2 & A3).
/// Merges My Bookings and Job Board into a unified operations & opportunity hub.
class WorkerJobsScreen extends StatefulWidget {
  const WorkerJobsScreen({
    super.key,
    this.initialSegment = JobsSegment.bookings,
    this.initialGigFilter,
  });

  final JobsSegment initialSegment;
  final String? initialGigFilter;

  @override
  State<WorkerJobsScreen> createState() => _WorkerJobsScreenState();
}

class _WorkerJobsScreenState extends State<WorkerJobsScreen> {
  late JobsSegment _segment;
  BookingStatusFilter _bookingFilter = BookingStatusFilter.all;
  int _jobBoardFilterIndex = 0;
  String? _gigTitleFilter;

  int _lastCompletedCount = -1;
  late final ConfettiController _confettiController;

  static const _jobBoardFilters = ['All Jobs', 'Plumbing', 'Electrical', '≤ 5 mi', 'Newest'];

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment;
    _gigTitleFilter = widget.initialGigFilter;
    _confettiController = ConfettiController(duration: const Duration(seconds: 1));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Read optional arguments passed via route
        final args = ModalRoute.of(context)?.settings.arguments;
        if (args is Map<String, dynamic>) {
          if (args['segment'] == 1 || args['segment'] == JobsSegment.jobBoard) {
            setState(() => _segment = JobsSegment.jobBoard);
          }
          if (args['gigTitle'] is String) {
            setState(() => _gigTitleFilter = args['gigTitle'] as String);
          }
        }

        context.read<BookingController>().loadBookings();
        context.read<JobController>().loadJobBoard();
      }
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookingCtrl = context.watch<BookingController>();
    final jobCtrl = context.watch<JobController>();

    final allBookings = bookingCtrl.bookings;
    final completedBookings = allBookings
        .where((b) => b.status == BookingStatus.past || b.status == BookingStatus.awaitingClientReview)
        .toList();

    double totalEarnings = 0;
    for (final b in completedBookings) {
      final val = b.cashReceived;
      if (val != null) {
        totalEarnings += val;
      } else {
        final clean = b.total.replaceAll(RegExp(r'[^\d.]'), '');
        final parsed = double.tryParse(clean);
        if (parsed != null) totalEarnings += parsed;
      }
    }

    if (bookingCtrl.hasLoadedBookings) {
      if (_lastCompletedCount != -1 && completedBookings.length > _lastCompletedCount) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _confettiController.play());
      }
      _lastCompletedCount = completedBookings.length;
    }

    final pendingCount = allBookings.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.proposed).length;
    final activeBookingsCount = allBookings.where((b) => b.status != BookingStatus.declined && b.status != BookingStatus.expired).length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                // Top Header with Segmented Switcher (Design 1a Phone A2 & A3)
                _buildHeader(context, totalEarnings, activeBookingsCount, pendingCount),

                // Main Content Body (Bookings or Job Board)
                Expanded(
                  child: _segment == JobsSegment.bookings
                      ? _buildBookingsSegment(allBookings, pendingCount)
                      : _buildJobBoardSegment(jobCtrl.boardJobs, jobCtrl.isLoading),
                ),
              ],
            ),

            // Bottom Navigation
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.jobs),
            ),

            // Confetti Celebration
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: 1.5708,
                maxBlastForce: 6,
                minBlastForce: 2,
                emissionFrequency: 0.05,
                numberOfParticles: 20,
                gravity: 0.12,
                colors: const [SL.teal, SL.tealLight, SL.gold, Color(0xFF00C2B8)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER WITH SEGMENTED SWITCHER (DESIGN 1A PHONE A2 & A3) ---
  Widget _buildHeader(BuildContext context, double totalEarnings, int activeBookingsCount, int pendingCount) {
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
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jobs',
                            style: SL.sora(20, weight: FontWeight.w800, color: Colors.white, spacing: -.3),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Requests & new work',
                            style: SL.manrope(12, color: Colors.white.withValues(alpha: .85)),
                          ),
                        ],
                      ),

                      // Top-Right "\$XXX Earned" Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .2),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white.withValues(alpha: .3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 1.4),
                              ),
                              child: const Center(
                                child: Text(
                                  '\$',
                                  style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '\$${totalEarnings.toStringAsFixed(0)} Earned',
                              style: SL.sora(12, weight: FontWeight.w800, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Segmented Switcher inside Header: [ My Bookings ] vs [ Job Board ]
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: .25)),
                    ),
                    child: Row(
                      children: [
                        // Segment 0: My Bookings
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _segment = JobsSegment.bookings),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _segment == JobsSegment.bookings ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                                boxShadow: _segment == JobsSegment.bookings
                                    ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'My Bookings',
                                    style: SL.sora(12.5,
                                        weight: _segment == JobsSegment.bookings ? FontWeight.w800 : FontWeight.w600,
                                        color: _segment == JobsSegment.bookings ? SL.tealDeep : Colors.white),
                                  ),
                                  if (pendingCount > 0 || activeBookingsCount > 0) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _segment == JobsSegment.bookings
                                            ? const Color(0xFFF7FAFB)
                                            : Colors.white.withValues(alpha: .25),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '${pendingCount > 0 ? pendingCount : activeBookingsCount}',
                                        style: SL.manrope(10,
                                            weight: FontWeight.w800,
                                            color: _segment == JobsSegment.bookings ? const Color(0xFF31424D) : Colors.white),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Segment 1: Job Board
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _segment = JobsSegment.jobBoard),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _segment == JobsSegment.jobBoard ? Colors.white : Colors.transparent,
                                borderRadius: BorderRadius.circular(11),
                                boxShadow: _segment == JobsSegment.jobBoard
                                    ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))]
                                    : null,
                              ),
                              child: Text(
                                'Job Board',
                                style: SL.sora(12.5,
                                    weight: _segment == JobsSegment.jobBoard ? FontWeight.w800 : FontWeight.w600,
                                    color: _segment == JobsSegment.jobBoard ? const Color(0xFFC8471F) : Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // SEGMENT 1: MY BOOKINGS VIEW (PHONE A2)
  // ==========================================
  Widget _buildBookingsSegment(List<Booking> allBookings, int pendingCount) {
    List<Booking> filteredList = List.from(allBookings);

    // Apply Gig Title Filter if passed
    if (_gigTitleFilter != null) {
      filteredList = filteredList
          .where((b) =>
              b.service.toLowerCase().contains(_gigTitleFilter!.toLowerCase()) ||
              b.description.toLowerCase().contains(_gigTitleFilter!.toLowerCase()))
          .toList();
    }

    // Apply Status Filter
    switch (_bookingFilter) {
      case BookingStatusFilter.pending:
        filteredList = filteredList.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.proposed).toList();
        break;
      case BookingStatusFilter.confirmed:
        filteredList = filteredList.where((b) => b.status == BookingStatus.confirmed).toList();
        break;
      case BookingStatusFilter.inProgress:
        filteredList = filteredList.where((b) => b.status == BookingStatus.inProgress || b.status == BookingStatus.awaitingClientReview).toList();
        break;
      case BookingStatusFilter.completed:
        filteredList = filteredList.where((b) => b.status == BookingStatus.past).toList();
        break;
      case BookingStatusFilter.cancelled:
        filteredList = filteredList.where((b) => b.status == BookingStatus.declined || b.status == BookingStatus.expired).toList();
        break;
      case BookingStatusFilter.all:
        break;
    }

    final pendingTotal = allBookings.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.proposed).length;
    final confirmedTotal = allBookings.where((b) => b.status == BookingStatus.confirmed).length;
    final completedTotal = allBookings.where((b) => b.status == BookingStatus.past).length;
    final cancelledTotal = allBookings.where((b) => b.status == BookingStatus.declined || b.status == BookingStatus.expired).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        // Gig Filter Tag (if filtered from My Gigs)
        if (_gigTitleFilter != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2F1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SL.teal.withValues(alpha: .3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.filter_alt_outlined, size: 16, color: SL.tealDeep),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bookings for: $_gigTitleFilter',
                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.tealDeep),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _gigTitleFilter = null),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                    child: const Icon(Icons.close_rounded, size: 14, color: SL.navy),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Status Filter Chips Row (All, Pending, Confirmed, Completed, Cancelled)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildBookingFilterChip('All (${allBookings.length})', BookingStatusFilter.all),
              const SizedBox(width: 8),
              _buildBookingFilterChip('Pending ($pendingTotal)', BookingStatusFilter.pending, isAttention: pendingTotal > 0),
              const SizedBox(width: 8),
              _buildBookingFilterChip('Confirmed ($confirmedTotal)', BookingStatusFilter.confirmed),
              const SizedBox(width: 8),
              _buildBookingFilterChip('Completed ($completedTotal)', BookingStatusFilter.completed),
              const SizedBox(width: 8),
              _buildBookingFilterChip('Cancelled ($cancelledTotal)', BookingStatusFilter.cancelled),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // List of Bookings
        if (filteredList.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 40, color: SL.muted),
                const SizedBox(height: 12),
                Text('No bookings found', style: SL.sora(15, weight: FontWeight.w700, color: SL.navy)),
                const SizedBox(height: 4),
                Text(
                  _gigTitleFilter != null
                      ? 'No bookings matching "$_gigTitleFilter" under this filter.'
                      : 'Client requests matching the selected filter will appear here.',
                  style: SL.manrope(12.5, color: SL.muted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final booking in filteredList) ...[
            _buildBookingCard(booking),
            const SizedBox(height: 14),
          ],
        Builder(builder: (context) {
          final c = context.watch<BookingController>();
          // Each list's first page holds 50; offer more only once the worker has at least that many.
          if (!c.hasMoreWorker || allBookings.length < 50) return const SizedBox.shrink();
          return Center(
            child: TextButton(
              onPressed: c.isLoadingMore ? null : () => c.loadMoreWorker(),
              child: Text(c.isLoadingMore ? 'Loading…' : 'Load more jobs',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBookingFilterChip(String label, BookingStatusFilter filter, {bool isAttention = false}) {
    final isSelected = _bookingFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _bookingFilter = filter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? SL.teal : const Color(0xFFF7FAFB),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: isSelected ? SL.teal : (isAttention ? const Color(0xFFFFB74D) : const Color(0xFFE3EAED)),
          ),
          boxShadow: isSelected ? SL.cardShadow : null,
        ),
        child: Text(
          label,
          style: SL.manrope(
            11.5,
            weight: isSelected ? FontWeight.w800 : FontWeight.w700,
            color: isSelected ? Colors.white : (isAttention ? const Color(0xFFE65100) : const Color(0xFF122028)),
          ),
        ),
      ),
    );
  }

  // --- BOOKING CARD WITH 4-STEP STEPPER & CASH-FIRST UI (PHONE A2) ---
  Widget _buildBookingCard(Booking booking) {
    final isPending = booking.status == BookingStatus.pending;
    final isConfirmed = booking.status == BookingStatus.confirmed;
    final isProposed = booking.status == BookingStatus.proposed;
    final isInProgress = booking.status == BookingStatus.inProgress || booking.status == BookingStatus.awaitingClientReview;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SL.rCardLg),
        boxShadow: const [
          BoxShadow(color: Color(0x14082C34), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Client Avatar + Name + Rating/Service + Status Badge
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _getAvatarGradient(booking.clientName),
                ),
                child: Center(
                  child: Text(
                    booking.clientInitials,
                    style: SL.sora(14, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.sora(14, weight: FontWeight.w800, color: const Color(0xFF122028)),
                    ),
                    const SizedBox(height: 2),
                    // One line: a long service/offer text must not push the status badge around.
                    Text(
                      '★ ${displayClientRating(booking)} · ${booking.service}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.manrope(11.5, weight: FontWeight.w600, color: SL.muted),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(booking.status),
            ],
          ),
          const SizedBox(height: 12),

          // 4-Stage Interactive Status Stepper
          SLStatusStepper(
            currentStage: _getStepperIndex(booking.status),
          ),
          const SizedBox(height: 12),

          // Details Box (Date, Time, Address, Price & Cash Term)
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF7FAFB),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFE3EAED)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date & Time
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF122028)),
                    const SizedBox(width: 6),
                    Text(
                      '${booking.dateLabel} · ${booking.timeLabel}',
                      style: SL.manrope(12, weight: FontWeight.w700, color: const Color(0xFF122028)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Address
                if (booking.address.isNotEmpty)
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: SL.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          booking.address,
                          style: SL.manrope(11.5, color: SL.body),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),

                // Cash Notice
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: SL.tealDeep, width: 1.4),
                      ),
                      child: const Center(
                        child: Text(
                          '\$',
                          style: TextStyle(color: SL.tealDeep, fontSize: 8, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      booking.total,
                      style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isPending ? 'cash on completion' : 'cash on arrival',
                      style: SL.manrope(11, color: SL.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Action Buttons
          if (isPending) ...[
            Row(
              children: [
                // Accept
                Expanded(
                  flex: 4,
                  child: GestureDetector(
                    onTap: () async {
                      final controller = context.read<BookingController>();
                      final ok = await controller.accept(booking);
                      if (!mounted) return;
                      if (ok) {
                        slSnack(context, 'Booking accepted! Added to upcoming schedule.');
                      } else {
                        slSnack(context, controller.errorMessage ?? 'Could not accept this booking',
                            icon: Icons.error_outline);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00A9B5), Color(0xFF0097A7)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: const [
                          BoxShadow(color: Color(0x660097A7), blurRadius: 10, offset: Offset(0, 4)),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text('Accept', style: SL.sora(12, weight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Reschedule
                Expanded(
                  flex: 5,
                  child: GestureDetector(
                    onTap: () => _showRescheduleBottomSheet(context, booking),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFE3EAED), width: 1.3),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_month_outlined, size: 13, color: Color(0xFF122028)),
                          const SizedBox(width: 5),
                          Text('Reschedule', style: SL.sora(12, weight: FontWeight.w800, color: const Color(0xFF122028))),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Decline
                Expanded(
                  flex: 4,
                  child: GestureDetector(
                    onTap: () async {
                      final controller = context.read<BookingController>();
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
                          title: Text('Decline this request?', style: SL.sora(16)),
                          content: Text("${booking.clientName.split(' ').first} will be told. This can't be undone.",
                              style: SL.manrope(13, color: SL.body, height: 1.5)),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text('Keep request', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text('Decline', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !mounted) return;
                      final ok = await controller.decline(booking);
                      if (!mounted) return;
                      if (ok) {
                        slSnack(context, 'Booking request declined');
                      } else {
                        slSnack(context, controller.errorMessage ?? 'Could not decline this booking',
                            icon: Icons.error_outline);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDEEEC),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFEBC5C3), width: 1.3),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.close_rounded, size: 14, color: Color(0xFFB3423E)),
                          const SizedBox(width: 4),
                          Text('Decline', style: SL.sora(12, weight: FontWeight.w800, color: const Color(0xFFB3423E))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (isProposed) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFB74D)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_send_rounded, size: 16, color: Color(0xFFE65100)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reschedule proposal sent (${booking.proposedDate} at ${booking.proposedTime}). Waiting for client.',
                      style: SL.manrope(11.5, weight: FontWeight.w600, color: const Color(0xFFE65100)),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (isConfirmed || isInProgress) ...[
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pushNamed(
                      context,
                      isInProgress ? Routes.completeJob : Routes.workerJobDetail,
                      arguments: booking,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00A9B5), Color(0xFF0097A7)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: const [
                          BoxShadow(color: Color(0x660097A7), blurRadius: 10, offset: Offset(0, 4)),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(isInProgress ? Icons.check : Icons.play_arrow_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(isInProgress ? 'Complete Job' : 'Start Job',
                              style: SL.sora(12, weight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pushNamed(
                      context,
                      Routes.chat,
                      arguments: {'otherUserId': booking.clientId, 'partnerName': booking.clientName},
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFE3EAED), width: 1.3),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: Color(0xFF122028)),
                          const SizedBox(width: 5),
                          Text('Message', style: SL.sora(12, weight: FontWeight.w800, color: const Color(0xFF122028))),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // SEGMENT 2: JOB BOARD VIEW (PHONE A3)
  // ==========================================
  Widget _buildJobBoardSegment(List<JobPost> boardJobs, bool isLoading) {
    if (isLoading && boardJobs.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
        children: const [
          SLSkeletonCard(),
          SizedBox(height: 12),
          SLSkeletonCard(),
        ],
      );
    }

    // Apply Filter Index
    List<JobPost> visibleJobs = boardJobs;
    if (_jobBoardFilterIndex == 1) {
      visibleJobs = boardJobs.where((j) => j.category.toLowerCase().contains('plumb')).toList();
    } else if (_jobBoardFilterIndex == 2) {
      visibleJobs = boardJobs.where((j) => j.category.toLowerCase().contains('electr')).toList();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        // Filter Chips: All Jobs, Plumbing, Electrical, <= 5 mi, Newest
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(_jobBoardFilters.length, (i) {
              final isSelected = _jobBoardFilterIndex == i;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _jobBoardFilterIndex = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected ? SL.teal : const Color(0xFFF7FAFB),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: isSelected ? SL.teal : const Color(0xFFE3EAED)),
                      boxShadow: isSelected ? SL.cardShadow : null,
                    ),
                    child: Text(
                      _jobBoardFilters[i],
                      style: SL.manrope(
                        11.5,
                        weight: isSelected ? FontWeight.w800 : FontWeight.w700,
                        color: isSelected ? Colors.white : const Color(0xFF122028),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        // List of Job Posts
        if (visibleJobs.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const Icon(Icons.work_outline_rounded, size: 40, color: SL.muted),
                const SizedBox(height: 12),
                Text('No open jobs nearby', style: SL.sora(15, weight: FontWeight.w700, color: SL.navy)),
                const SizedBox(height: 4),
                Text(
                  'New client job postings in your area will appear here automatically.',
                  style: SL.manrope(12.5, color: SL.muted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final job in visibleJobs) ...[
            _buildJobBoardCard(job),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  // --- JOB BOARD POST CARD (MATCHING DESIGN 1A PHONE A3) ---
  Widget _buildJobBoardCard(JobPost job) {
    final alreadySent = job.hasOffered;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SL.rCardLg),
        boxShadow: const [
          BoxShadow(color: Color(0x14082C34), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category Badge + Time Ago
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: _getCategoryColor(job.category).withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(job.category),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      job.category,
                      style: SL.manrope(11, weight: FontWeight.w800, color: _getCategoryColor(job.category)),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                job.postedTime,
                style: SL.manrope(11, weight: FontWeight.w600, color: const Color(0xFF8A97A3)),
              ),
            ],
          ),
          const SizedBox(height: 9),

          // Title
          Text(
            job.title,
            style: SL.manrope(14.5, weight: FontWeight.w800, color: const Color(0xFF122028)),
          ),
          const SizedBox(height: 4),

          // Description
          Text(
            job.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SL.manrope(12, color: SL.body, height: 1.5),
          ),
          const SizedBox(height: 9),

          // Location · Urgency
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 12, color: SL.muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${job.location} · ${job.urgency}',
                  style: SL.manrope(11.5, weight: FontWeight.w600, color: SL.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),
          Container(height: 1, color: const Color(0xFFF0F3F5)),
          const SizedBox(height: 11),

          // Footer: Budget, Offer Count, Action Button
          Row(
            children: [
              // Budget
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Budget', style: SL.manrope(10, weight: FontWeight.w600, color: const Color(0xFF8A97A3))),
                  const SizedBox(height: 1),
                  Row(
                    children: [
                      Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF122028), width: 1.4),
                        ),
                        child: const Center(
                          child: Text(
                            '\$',
                            style: TextStyle(color: Color(0xFF122028), fontSize: 7.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        job.budget,
                        style: SL.manrope(13, weight: FontWeight.w800, color: const Color(0xFF122028)),
                      ),
                    ],
                  ),
                ],
              ),
              const Spacer(),

              Text(
                '${job.offers} ${job.offers == 1 ? 'offer' : 'offers'}',
                style: SL.manrope(11, weight: FontWeight.w600, color: const Color(0xFF8A97A3)),
              ),
              const SizedBox(width: 10),

              // Action Button (Coral "Send Offer" or "Offer Sent ✓")
              if (alreadySent)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8A97A3),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    'Offer Sent ✓',
                    style: SL.sora(12, weight: FontWeight.w700, color: Colors.white),
                  ),
                )
              else
                GestureDetector(
                  onTap: () async {
                    await Navigator.pushNamed(context, Routes.sendOffer, arguments: job);
                    if (mounted) {
                      context.read<JobController>().loadJobBoard();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEF5F3B), Color(0xFFC8471F)],
                      ),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: const [
                        BoxShadow(color: Color(0x66C8471F), blurRadius: 10, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.send_rounded, size: 12, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          'Send Offer',
                          style: SL.sora(12, weight: FontWeight.w700, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // --- HELPERS ---
  int _getStepperIndex(BookingStatus status) {
    switch (status) {
      case BookingStatus.pending:
      case BookingStatus.proposed:
        return 0;
      case BookingStatus.confirmed:
        return 1;
      case BookingStatus.inProgress:
      case BookingStatus.awaitingClientReview:
        return 2;
      case BookingStatus.past:
        return 3;
      case BookingStatus.declined:
      case BookingStatus.expired:
        return 0;
    }
  }

  Widget _buildStatusBadge(BookingStatus status) {
    String label;
    Color bg;
    Color fg;

    switch (status) {
      case BookingStatus.pending:
        label = 'PENDING';
        bg = const Color(0xFFFFF3E0);
        fg = const Color(0xFFB45309);
        break;
      case BookingStatus.proposed:
        label = 'PROPOSED';
        bg = const Color(0xFFE1F5FE);
        fg = const Color(0xFF0288D1);
        break;
      case BookingStatus.confirmed:
        label = 'CONFIRMED';
        bg = const Color(0xFFE8F5E9);
        fg = const Color(0xFF2E7D32);
        break;
      case BookingStatus.inProgress:
      case BookingStatus.awaitingClientReview:
        label = 'IN PROGRESS';
        bg = const Color(0x1A0097A7);
        fg = const Color(0xFF00838F);
        break;
      case BookingStatus.past:
        label = 'COMPLETED';
        bg = const Color(0xFFF1F8E9);
        fg = const Color(0xFF33691E);
        break;
      case BookingStatus.declined:
      case BookingStatus.expired:
        label = 'CANCELLED';
        bg = const Color(0xFFFFEBEE);
        fg = const Color(0xFFC62828);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label, style: SL.manrope(10, weight: FontWeight.w800, color: fg)),
    );
  }

  LinearGradient _getAvatarGradient(String name) {
    final code = name.hashCode;
    if (code % 3 == 0) {
      return const LinearGradient(colors: [Color(0xFFE0762F), Color(0xFFF0A868)]);
    } else if (code % 3 == 1) {
      return const LinearGradient(colors: [Color(0xFF0097A7), Color(0xFF00C2B8)]);
    }
    return const LinearGradient(colors: [Color(0xFF7C5CD6), Color(0xFF9E86E3)]);
  }

  Color _getCategoryColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('electr')) return const Color(0xFFB8641F);
    if (lower.contains('plumb')) return const Color(0xFF006E7C);
    if (lower.contains('lawn') || lower.contains('gard')) return const Color(0xFF2A7440);
    if (lower.contains('clean')) return const Color(0xFF523B96);
    return const Color(0xFF00838F);
  }

  void _showRescheduleBottomSheet(BuildContext context, Booking booking) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    String selectedTimeSlot = '10:00 AM';
    final timeSlots = ['08:00 AM', '10:00 AM', '01:00 PM', '03:30 PM', '05:00 PM'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(22, 20, 22, MediaQuery.of(ctx).viewInsets.bottom + 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0xFFE3EAED), borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Propose New Date & Time', style: SL.sora(16, weight: FontWeight.w800, color: const Color(0xFF122028))),
              const SizedBox(height: 4),
              Text('Send an alternative schedule proposal to ${booking.clientName}.', style: SL.manrope(12.5, color: SL.muted)),
              const SizedBox(height: 18),

              Text('Select Proposed Date', style: SL.manrope(12, weight: FontWeight.w700, color: const Color(0xFF122028))),
              const SizedBox(height: 8),
              Row(
                children: List.generate(3, (i) {
                  final day = DateTime.now().add(Duration(days: i + 1));
                  final isSelected = selectedDate.day == day.day;
                  final dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                  final label = '${dayNames[day.weekday - 1]}, ${day.month}/${day.day}';

                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setSheetState(() => selectedDate = day),
                      child: Container(
                        margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected ? SL.teal : const Color(0xFFF7FAFB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isSelected ? SL.teal : const Color(0xFFE3EAED)),
                        ),
                        child: Text(
                          label,
                          style: SL.manrope(11.5,
                              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              color: isSelected ? Colors.white : const Color(0xFF122028)),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),

              Text('Select Proposed Time Slot', style: SL.manrope(12, weight: FontWeight.w700, color: const Color(0xFF122028))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: timeSlots.map((slot) {
                  final isSelected = selectedTimeSlot == slot;
                  return GestureDetector(
                    onTap: () => setSheetState(() => selectedTimeSlot = slot),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? SL.teal : Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: isSelected ? SL.teal : const Color(0xFFE3EAED)),
                      ),
                      child: Text(
                        slot,
                        style: SL.manrope(12,
                            weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : const Color(0xFF122028)),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () async {
                  final ctrl = context.read<BookingController>();
                  final ok = await ctrl.propose(
                    booking,
                    _combineDateAndSlot(selectedDate, selectedTimeSlot),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  if (ok) {
                    slSnack(context, 'Reschedule proposal sent to ${booking.clientName}!');
                  } else {
                    slSnack(context, ctrl.errorMessage ?? "Couldn't send the reschedule proposal",
                        icon: Icons.error_outline);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00A9B5), Color(0xFF0097A7)],
                    ),
                    borderRadius: BorderRadius.circular(SL.rBtn),
                    boxShadow: const [
                      BoxShadow(color: Color(0x660097A7), blurRadius: 16, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Text('Send Reschedule Proposal',
                      style: SL.sora(14, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Grafts a time slot (e.g. "03:30 PM") onto the sheet's already-real
  /// [selectedDate] to get the concrete proposed [DateTime].
  DateTime _combineDateAndSlot(DateTime day, String slot) {
    var hour = 10;
    var minute = 0;
    final tm = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp])[Mm]').firstMatch(slot);
    if (tm != null) {
      hour = int.parse(tm.group(1)!) % 12;
      minute = int.parse(tm.group(2)!);
      if (tm.group(3)!.toLowerCase() == 'p') hour += 12;
    }
    return DateTime(day.year, day.month, day.day, hour, minute);
  }
}
