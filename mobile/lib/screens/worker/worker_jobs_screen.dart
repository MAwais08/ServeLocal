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

/// U — Worker · My Jobs (interactive tabs).
class WorkerJobsScreen extends StatefulWidget {
  const WorkerJobsScreen({super.key});

  @override
  State<WorkerJobsScreen> createState() => _WorkerJobsScreenState();
}

class _WorkerJobsScreenState extends State<WorkerJobsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final requests = controller.pendingRequests;
    final confirmed = controller.confirmed;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.headerGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  padding:
                      EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('My jobs', style: SL.sora(21, color: Colors.white, spacing: -.4)),
                      const SizedBox(height: 13),
                      Row(
                        children: [
                          SLHeaderPill('Upcoming (${confirmed.length + MockData.upcomingJobs.length})',
                              selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
                          const SizedBox(width: 8),
                          SLHeaderPill('Pending (${requests.length})',
                              selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
                          const SizedBox(width: 8),
                          SLHeaderPill('Completed',
                              selected: _tab == 2, onTap: () => setState(() => _tab = 2)),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                    children: switch (_tab) {
                      1 => _pendingItems(context, requests),
                      2 => [
                          _completedList(controller.bookings
                              .where((b) =>
                                  b.status == BookingStatus.past ||
                                  b.status == BookingStatus.awaitingClientReview)
                              .toList())
                        ],
                      _ => [
                          for (final b in confirmed) ...[
                            _bookingCard(context, b),
                            const SizedBox(height: 11),
                          ],
                          for (final job in MockData.upcomingJobs) ...[
                            _upcomingCard(context, job),
                            const SizedBox(height: 11),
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
          ],
        ),
      ),
    );
  }

  // A booking the pro accepted (from the shared BookingController) shown as a job.
  Widget _bookingCard(BuildContext context, Booking b) {
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail, arguments: b),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${b.dateLabel} · ${b.timeLabel}',
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
              ),
              const SLStatusBadge.confirmed(),
            ],
          ),
          const SizedBox(height: 5),
          Text('${b.service} · ${b.clientName}', style: SL.manrope(14, weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${b.address} · '),
              TextSpan(
                  text: '\$${b.total.toStringAsFixed(0)}',
                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.ink)),
            ]),
            style: SL.manrope(12, color: SL.muted),
          ),
        ],
      ),
    );
  }

  Widget _upcomingCard(BuildContext context, WorkerJob job) {
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(job.when,
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
              ),
              const SLStatusBadge.confirmed(),
            ],
          ),
          const SizedBox(height: 5),
          Text('${job.title} · ${job.client}', style: SL.manrope(14, weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${job.where} · '),
              TextSpan(
                  text: job.amount,
                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.ink)),
            ]),
            style: SL.manrope(12, color: SL.muted),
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
          subtitle: 'When a client requests you, it appears here to accept or reschedule.',
        ),
      ];
    }
    return [
      for (final b in requests) ...[
        _requestCard(context, b),
        const SizedBox(height: 11),
      ],
    ];
  }

  Widget _requestCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      onTap: () => Navigator.pushNamed(context, Routes.incomingRequest),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.clientInitials, gradient: SL.avatarOrange, size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text(b.service, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              const SLStatusBadge.requested(),
            ],
          ),
          const SizedBox(height: 10),
          Text('${b.dateLabel} · ${b.timeLabel} · \$${b.total.toStringAsFixed(0)} cash',
              style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _pBtn('Accept', filled: true, onTap: () {
                  controller.accept(b);
                  slSnack(context, 'Request accepted');
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _pBtn('Decline', danger: true, onTap: () {
                  controller.decline(b);
                  slSnack(context, 'Request declined', icon: Icons.cancel_outlined);
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _pBtn('Reschedule',
                    teal: true, onTap: () => Navigator.pushNamed(context, Routes.incomingRequest)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pBtn(String label,
      {bool filled = false, bool danger = false, bool teal = false, required VoidCallback onTap}) {
    final fg = filled
        ? Colors.white
        : danger
            ? SL.redDark
            : teal
                ? SL.tealDeep
                : SL.label;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label, style: SL.sora(12.5, color: fg)),
      ),
    );
  }

  Widget _completedList(List<Booking> completed) {
    if (completed.isEmpty) {
      return const SLEmptyState(
        icon: Icons.task_alt_outlined,
        title: 'No completed jobs yet',
        subtitle: "Jobs you mark complete will show up here, including ones still awaiting the client's review.",
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Completed · ${completed.length} total',
            style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.muted)),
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
              for (var i = 0; i < completed.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  decoration: BoxDecoration(
                    border: i == completed.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: SL.divider)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${completed[i].service} · ${completed[i].clientName}',
                                style: SL.manrope(13.5, weight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(
                                completed[i].status == BookingStatus.awaitingClientReview
                                    ? 'Awaiting client review'
                                    : completed[i].dateLabel,
                                style: SL.manrope(11.5, color: SL.hint)),
                          ],
                        ),
                      ),
                      Text(completed[i].cashReceived != null
                              ? '+\$${completed[i].cashReceived!.toStringAsFixed(0)}'
                              : '+\$${completed[i].total.toStringAsFixed(0)}',
                          style: SL.sora(14, weight: FontWeight.w800, color: SL.green)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
