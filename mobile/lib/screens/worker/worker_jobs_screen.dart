import 'package:confetti/confetti.dart';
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

/// Worker · My Jobs & Booking Requests Dashboard.
class WorkerJobsScreen extends StatefulWidget {
  const WorkerJobsScreen({super.key});

  @override
  State<WorkerJobsScreen> createState() => _WorkerJobsScreenState();
}

class _WorkerJobsScreenState extends State<WorkerJobsScreen> {
  int _tab = 0;
  int _lastCompletedCount = -1;
  late final ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 1));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BookingController>().loadBookings();
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final requests = controller.pendingRequests;
    final confirmed = controller.confirmed;
    final completed = controller.bookings
        .where((b) =>
            b.status == BookingStatus.past ||
            b.status == BookingStatus.awaitingClientReview)
        .toList();

    double totalEarnings = 0;
    for (final b in completed) {
      final val = b.cashReceived ?? b.total;
      if (val is num) totalEarnings += val.toDouble();
    }

    if (controller.hasLoadedBookings) {
      if (_lastCompletedCount != -1 && completed.length > _lastCompletedCount) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _confettiController.play());
      }
      _lastCompletedCount = completed.length;
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                // Enhanced Gradient Header with Quick Metrics
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.headerGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  padding: EdgeInsets.fromLTRB(
                      22, MediaQuery.paddingOf(context).top + 14, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('My Jobs & Requests',
                                  style: SL.sora(21, color: Colors.white, spacing: -.4)),
                              const SizedBox(height: 3),
                              Text('Manage client requests & job schedule',
                                  style: SL.manrope(12.5, color: Colors.white.withValues(alpha: .8))),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .2),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: Colors.white.withValues(alpha: .3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.payments_outlined, size: 14, color: Colors.white),
                                const SizedBox(width: 4),
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: totalEarnings),
                                  duration: slMotion(context, 900.ms),
                                  builder: (_, value, __) => Text('\$${value.toStringAsFixed(0)} Earned',
                                      style: SL.sora(12, weight: FontWeight.w800, color: Colors.white)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Segmented Metric Tabs
                      Row(
                        children: [
                          Expanded(
                            child: _tabButton('Upcoming', '${confirmed.length}', 0),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _tabButton('Requests', '${requests.length}', 1),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _tabButton('Completed', '${completed.length}', 2),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Main Content List
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                    children: switch (_tab) {
                      1 => _pendingItems(context, requests),
                      2 => [_completedList(completed)],
                      _ => confirmed.isEmpty
                          ? const [
                              SizedBox(height: 40),
                              SLEmptyState(
                                icon: Icons.calendar_today_outlined,
                                title: 'No upcoming jobs scheduled',
                                subtitle: 'Accepted client bookings will appear here.',
                              ),
                            ]
                          : [
                              for (var i = 0; i < confirmed.length; i++) ...[
                                Slidable(
                                  key: ValueKey(confirmed[i].id),
                                  endActionPane: ActionPane(
                                    motion: const DrawerMotion(),
                                    extentRatio: 0.24,
                                    children: [
                                      SlidableAction(
                                        onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                                            arguments: {'otherUserId': confirmed[i].clientId, 'partnerName': confirmed[i].clientName}),
                                        backgroundColor: SL.teal,
                                        foregroundColor: Colors.white,
                                        icon: Icons.chat_bubble_outline_rounded,
                                        label: 'Message',
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ],
                                  ),
                                  child: _bookingCard(context, confirmed[i])
                                      .animate(delay: slMotion(context, (i * 90).ms))
                                      .fadeIn(duration: slMotion(context, 320.ms))
                                      .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ],
                    },
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.gigs),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: 1.5708, // straight down, in radians
                numberOfParticles: 24,
                maxBlastForce: 18,
                minBlastForce: 8,
                gravity: 0.3,
                colors: const [SL.teal, SL.tealMint, SL.gold, SL.greenBright],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabButton(String title, String badge, int index) {
    final isSelected = _tab == index;
    return GestureDetector(
      onTap: () => setState(() => _tab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.white.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.white : Colors.white.withValues(alpha: .25),
          ),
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
                style: SL.sora(12,
                    weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? SL.ink : Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? SL.teal.withValues(alpha: .15) : Colors.white.withValues(alpha: .25),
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

  // A booking the pro accepted shown as an active job card.
  Widget _bookingCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    return SLCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      shadow: SL.cardShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.clientInitials, gradient: SL.avatarTeal, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.star_rounded, size: 11, color: SL.gold),
                        ),
                        TextSpan(text: ' ${displayClientRating(b)} · '),
                        TextSpan(text: b.service),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.manrope(12, color: SL.muted, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              b.status == BookingStatus.inProgress
                  ? const SLStatusBadge.inProgress()
                  : const SLStatusBadge.confirmed(),
            ],
          ),
          const SizedBox(height: 12),
          SLStatusStepper(currentStage: bookingStepperStage(b) ?? 1),
          const SizedBox(height: 12),

          // Job details container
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
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '\$${b.total.toStringAsFixed(0)}',
                            style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                        TextSpan(
                            text: ' cash payment on arrival',
                            style: SL.manrope(11.5, color: SL.muted)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: b.status == BookingStatus.inProgress
                    ? _actionBtn(
                        label: 'Complete Job',
                        icon: Icons.check_circle_outline_rounded,
                        filled: true,
                        onTap: () {
                          controller.select(b);
                          Navigator.pushNamed(context, Routes.completeJob, arguments: b);
                        },
                      )
                    : _actionBtn(
                        label: 'Start Job',
                        icon: Icons.play_circle_outline_rounded,
                        filled: true,
                        onTap: () {
                          controller.startJob(b);
                          slSnack(context, 'Job started! Mark complete when finished.');
                        },
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionBtn(
                  label: 'Message',
                  icon: Icons.chat_bubble_outline_rounded,
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': b.clientId, 'partnerName': b.clientName}),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _pendingItems(BuildContext context, List<Booking> requests) {
    if (requests.isEmpty) {
      return const [
        SizedBox(height: 40),
        SLEmptyState(
          icon: Icons.inbox_outlined,
          title: 'No pending requests',
          subtitle: 'When a client requests your service, it will appear here to accept or reschedule.',
        ),
      ];
    }
    return [
      for (var i = 0; i < requests.length; i++) ...[
        _requestCard(context, requests[i])
            .animate(delay: slMotion(context, (i * 90).ms))
            .fadeIn(duration: slMotion(context, 320.ms))
            .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
        const SizedBox(height: 14),
      ],
    ];
  }

  Widget _requestCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.clientInitials, gradient: SL.avatarOrange, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.star_rounded, size: 11, color: SL.gold),
                        ),
                        TextSpan(text: ' ${displayClientRating(b)} · '),
                        TextSpan(text: b.service),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.manrope(12, color: SL.muted, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              b.status == BookingStatus.proposed
                  ? const SLStatusBadge.proposed()
                  : const SLStatusBadge.requested(),
            ],
          ),
          const SizedBox(height: 12),
          SLStatusStepper(currentStage: bookingStepperStage(b) ?? 0),
          const SizedBox(height: 12),

          // Appointment & Fee Card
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
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '\$${b.total.toStringAsFixed(0)}',
                            style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                        TextSpan(
                            text: ' cash to receive on completion',
                            style: SL.manrope(11.5, color: SL.muted)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Action Buttons: Accept / Reschedule / Decline
          Row(
            children: [
              Expanded(
                flex: 5,
                child: () {
                  final isAccepting = controller.isAccepting(b.id) || controller.isAccepting(b.ref);
                  return _actionBtn(
                    label: isAccepting ? 'Accepting...' : 'Accept',
                    icon: isAccepting ? null : Icons.check_rounded,
                    filled: true,
                    onTap: isAccepting
                        ? null
                        : () {
                            controller.accept(b);
                            slSnack(context, 'Booking request accepted!');
                          },
                  );
                }(),
              ),

              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: _actionBtn(
                  label: 'Reschedule',
                  icon: Icons.calendar_month_rounded,
                  onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.incomingRequest);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: _actionBtn(
                  label: 'Decline',
                  icon: Icons.close_rounded,
                  danger: true,
                  onTap: () {
                    controller.decline(b);
                    slSnack(context, 'Booking request declined', icon: Icons.info_outline);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required String label,
    IconData? icon,
    bool filled = false,
    bool danger = false,
    VoidCallback? onTap,
  }) {
    final fg = filled
        ? Colors.white
        : danger
            ? SL.redDark
            : SL.ink;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled
              ? (onTap == null ? SL.teal.withValues(alpha: .6) : SL.teal)
              : danger
                  ? const Color(0xFFFFEBEE)
                  : Colors.white,
          border: filled
              ? null
              : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(12),
          boxShadow: filled && onTap != null
              ? [
                  BoxShadow(
                    color: SL.teal.withValues(alpha: .28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 4),
            ],
            Text(label, style: SL.sora(12, weight: FontWeight.w800, color: fg)),
          ],
        ),
      ),
    );
  }


  Widget _completedList(List<Booking> completed) {
    if (completed.isEmpty) {
      return const SLEmptyState(
        icon: Icons.task_alt_outlined,
        title: 'No completed jobs yet',
        subtitle: "Jobs you complete will show up here along with earnings history.",
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Job History (${completed.length})',
                style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
            Text('Sorted by recent', style: SL.manrope(11.5, color: SL.muted)),
          ],
        ),
        const SizedBox(height: 12),
        for (final b in completed) ...[
          SLCard(
            padding: const EdgeInsets.all(15),
            radius: 16,
            shadow: SL.cardShadow,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2F1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_rounded, size: 20, color: SL.tealDeep),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.service, style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                      const SizedBox(height: 2),
                      Text('Client: ${b.clientName} · ${b.dateLabel}',
                          style: SL.manrope(12, color: SL.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      b.cashReceived != null
                          ? '+\$${b.cashReceived!.toStringAsFixed(0)}'
                          : '+\$${b.total.toStringAsFixed(0)}',
                      style: SL.sora(14.5, weight: FontWeight.w800, color: SL.green),
                    ),
                    Text('Cash Received', style: SL.manrope(10.5, color: SL.muted)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
