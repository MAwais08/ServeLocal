import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// 09 — Worker Dashboard (interactive availability toggle).
class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CalendarController>().ensureLoaded();
      context.read<ChatController>().loadInbox();
      context.read<BookingController>().loadBookings();
      context.read<JobController>().loadJobBoard();
      final id = context.read<SessionState>().user?.id;
      if (id != null && id.isNotEmpty) context.read<ReviewController>().load(id);
    });
  }

  /// This calendar week, Monday to Sunday (same window as the "booked" count), each normalised to the busiest day.
  /// An all-zero week returns all-zero bars — an empty chart, not a flat fake.
  ({List<double> bars, List<String> labels, List<int> counts}) _weeklyBookings(List<Booking> bookings) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    final counts = List<int>.filled(7, 0);
    for (final b in bookings) {
      final d = b.scheduledAt?.toLocal();
      if (d == null || b.status == BookingStatus.declined || b.status == BookingStatus.expired) continue;
      final day = DateTime(d.year, d.month, d.day);
      for (var i = 0; i < 7; i++) {
        if (day == days[i]) {
          counts[i]++;
          break;
        }
      }
    }
    final busiest = counts.fold<int>(0, (m, c) => c > m ? c : m);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return (
      bars: [for (final c in counts) busiest == 0 ? 0.0 : c / busiest],
      labels: [for (final d in days) letters[d.weekday - 1]],
      counts: counts,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final loaded = controller.hasLoadedBookings;
    final requestCount = controller.requestCount;
    final confirmed = controller.confirmed;
    final now = DateTime.now();
    final completedThisMonth = controller.bookings.where((b) =>
        (b.status == BookingStatus.past || b.status == BookingStatus.awaitingClientReview) &&
        b.scheduledAt != null &&
        b.scheduledAt!.year == now.year &&
        b.scheduledAt!.month == now.month);
    double earningsThisMonth = 0;
    for (final b in completedThisMonth) {
      earningsThisMonth += b.cashReceived ??
          double.tryParse(b.total.replaceAll(RegExp(r'[^\d.]'), '')) ??
          0;
    }
    final jobsDoneThisMonth = completedThisMonth.length;
    final openJobs = context.watch<JobController>().boardJobs.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                _header(context),
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: SLCard(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shadow: SL.floatShadow,
                      child: Row(
                        children: [
                          // A dash until the first load finishes, so a slow connection never shows false zeros.
                          SLStatCell(loaded ? '\$${earningsThisMonth.toStringAsFixed(0)}' : '–', 'This month',
                              valueColor: SL.teal),
                          SLStatCell(loaded ? '$jobsDoneThisMonth' : '–', 'Jobs done'),
                          Builder(builder: (context) {
                            final reviews = context.watch<ReviewController>().summary;
                            final rated = reviews.total > 0 && reviews.avgRating != null;
                            return SLStatCell(rated ? reviews.avgRating!.toStringAsFixed(1) : '–', 'Rating',
                                valueColor: SL.amber, divider: false);
                          }),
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
                      if (requestCount > 0) ...[
                        _requestBanner(context, requestCount),
                        const SizedBox(height: 16),
                      ],
                      _shortcutRow(context),
                      const SizedBox(height: 22),
                      Builder(builder: (context) {
                        final today = DateTime(now.year, now.month, now.day);
                        final todaysJobs = confirmed.where((b) {
                          if (b.scheduledAt == null) return false;
                          final local = b.scheduledAt!.toLocal();
                          return local.year == today.year && local.month == today.month && local.day == today.day;
                        }).toList();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SLSectionHeader('Today\'s jobs',
                                size: 16,
                                actionLabel: 'View all',
                                onAction: () => Navigator.pushNamed(context, Routes.workerJobs)),
                            const SizedBox(height: 11),
                            if (todaysJobs.isEmpty)
                              _todayEmpty(context, confirmed.where((b) => b.scheduledAt != null && b.scheduledAt!.isAfter(now)).toList()
                                ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!)))
                            else
                              for (var i = 0; i < todaysJobs.length; i++) ...[
                                if (i > 0) const SizedBox(height: 10),
                                _jobCard(context, todaysJobs[i]),
                              ],
                          ],
                        );
                      }),
                      const SizedBox(height: 18),
                      _earningsChart(context),
                      const SizedBox(height: 14),
                      _jobBoardCard(context, openJobs),
                    ],
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.dashboard),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requestBanner(BuildContext context, int count) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, Routes.incomingRequest),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SL.teal.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SL.teal.withValues(alpha: .3)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.notifications_active_rounded, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${context.read<BookingController>().capped(count, context.read<BookingController>().hasMoreWorker)} new booking request${count == 1 ? '' : 's'}',
                      style: SL.manrope(14, weight: FontWeight.w800)),
                  Text('Tap to accept, decline or suggest a time',
                      style: SL.manrope(12, color: SL.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: SL.teal),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final sessionState = context.watch<SessionState>();
    final user = sessionState.user;
    final avatarBytes = draft.avatarBytes ?? sessionState.avatarBytes;
    final avatarUrl = user?.avatarUrl;

    final name = user?.name ?? (draft.name.trim().isEmpty ? 'Pro' : draft.name.trim());
    final initials = user?.initials ?? 'P';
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
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 16, 22, 48),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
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
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                        )
                      : (avatarUrl != null && avatarUrl.isNotEmpty)
                          ? Image.network(
                              avatarUrl,
                              width: 52,
                              height: 52,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Text(initials, style: SL.sora(16, color: Colors.white)),
                            )
                          : Text(initials, style: SL.sora(16, color: Colors.white)),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SL.sora(17, color: Colors.white, spacing: -.3)),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: (user != null && user.trade.isNotEmpty) ? user.trade : 'Pro'),
                          if (context.watch<ReviewController>().summary.total == 0)
                            const TextSpan(text: ' · New pro')
                          else ...[
                            const TextSpan(text: ' · '),
                            const WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(Icons.star_rounded, size: 11, color: SL.yellow),
                            ),
                            TextSpan(
                                text:
                                    ' ${context.watch<ReviewController>().summary.avgRating!.toStringAsFixed(1)} (${context.watch<ReviewController>().summary.total})'),
                          ],
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.manrope(12, color: Colors.white.withValues(alpha: .8)),
                      ),
                    ],
                  ),
                ),
                Builder(builder: (context) {
                  final calendar = context.watch<CalendarController>();
                  final available = !calendar.vacationMode;
                  return GestureDetector(
                  onTap: !calendar.hasLoaded
                      ? null
                      : () async {
                          final ok = await calendar.setVacationMode(available);
                          if (!ok && context.mounted) {
                            slSnack(context, calendar.errorMessage ?? 'Could not update availability',
                                icon: Icons.error_outline);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: available ? SL.greenDot : SL.faint,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(available ? 'Available' : 'Away',
                            style: SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
                  ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A job for today: a time block on the left (the thing a worker scans for), then
  /// service, client and address, and the price or "cash on completion".
  Widget _jobCard(BuildContext context, Booking b) {
    final parts = b.timeLabel.split(' '); // e.g. "2:52 AM CT"
    final clock = parts.isNotEmpty ? parts[0] : b.timeLabel;
    final meridiem = parts.length > 1 ? parts[1] : '';
    final priced = (double.tryParse(b.total.toStringAsFixed(0)) ?? 0) > 0;
    return SLCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail, arguments: b),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 62,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [SL.teal.withValues(alpha: .16), SL.tealBright.withValues(alpha: .07)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(clock, style: SL.sora(16, weight: FontWeight.w800, color: SL.tealDeep)),
                if (meridiem.isNotEmpty)
                  Text(meridiem, style: SL.manrope(11, weight: FontWeight.w800, color: SL.tealDeep.withValues(alpha: .75))),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(14, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                _jobMeta(Icons.person_outline_rounded, b.clientName),
                const SizedBox(height: 2),
                _jobMeta(Icons.place_outlined, b.address),
                const SizedBox(height: 8),
                Text(priced ? '\$${b.total.toStringAsFixed(0)} cash' : 'Cash on completion',
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, size: 22, color: SL.hint),
        ],
      ),
    );
  }

  Widget _jobMeta(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 14, color: SL.hint),
        const SizedBox(width: 5),
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(12, color: SL.muted))),
      ],
    );
  }

  /// Empty state for "no jobs today": says so plainly and points at the next job, if any.
  Widget _todayEmpty(BuildContext context, List<Booking> upcoming) {
    final next = upcoming.isEmpty ? null : upcoming.first;
    String? nextLine;
    if (next != null) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final d = next.scheduledAt!.toLocal();
      nextLine = 'Next: ${days[d.weekday - 1]} ${d.day}/${d.month} · ${next.timeLabel} · ${next.service}';
    }
    return SLCard(
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.pushNamed(context, next != null ? Routes.workerJobs : Routes.jobBoard),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: SL.teal.withValues(alpha: .1), borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.event_available_rounded, size: 23, color: SL.tealDeep),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nothing scheduled today', style: SL.manrope(14, weight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(nextLine ?? 'Browse the Job Board to find your next job.',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: SL.manrope(12, color: SL.muted, height: 1.35)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 22, color: SL.hint),
        ],
      ),
    );
  }

  Widget _earningsChart(BuildContext context) {
    final bookings = context.watch<BookingController>().bookings;
    final week = _weeklyBookings(bookings);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
    final endOfWeek = startOfWeek.add(const Duration(days: 7));
    final booked = bookings.where((b) {
      if (b.scheduledAt == null) return false;
      final local = b.scheduledAt!.toLocal();
      return !local.isBefore(startOfWeek) && local.isBefore(endOfWeek) &&
             b.status != BookingStatus.declined && b.status != BookingStatus.expired;
    }).length;
    final loaded = context.watch<BookingController>().hasLoadedBookings;
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const trackHeight = 84.0;
    return SLCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('This week', style: SL.sora(15))),
              if (loaded && booked > 0)
                Text('$booked ${booked == 1 ? 'booking' : 'bookings'}',
                    style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
            ],
          ),
          const SizedBox(height: 14),
          if (loaded && booked == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: SL.teal.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.bar_chart_rounded, size: 22, color: SL.tealDeep),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No bookings this week', style: SL.manrope(13.5, weight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('Your week fills in as clients book you.',
                            style: SL.manrope(12, color: SL.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: trackHeight + 18,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (week.counts[i] > 0)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('${week.counts[i]}',
                                  style: SL.manrope(11, weight: FontWeight.w800,
                                      color: i == today.weekday - 1 ? SL.tealDeep : SL.muted)),
                            ),
                          // A faint full-height track behind each day, so an empty day still reads as a day.
                          SizedBox(
                            height: trackHeight - 18,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: SL.teal.withValues(alpha: .07),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                Container(
                                  height: week.bars[i] == 0 ? 0 : (trackHeight - 18) * week.bars[i],
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: i == today.weekday - 1
                                          ? const [SL.tealBright, SL.teal]
                                          : [SL.teal.withValues(alpha: .5), SL.teal.withValues(alpha: .34)],
                                    ),
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Text(dayNames[i],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: SL.manrope(10.5,
                            weight: i == today.weekday - 1 ? FontWeight.w800 : FontWeight.w600,
                            color: i == today.weekday - 1 ? SL.tealDeep : SL.hint)),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _jobBoardCard(BuildContext context, int openJobs) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, Routes.jobBoard),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: SL.navy, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.description_outlined, size: 19, color: SL.tealLight),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Job Board',
                      style: SL.manrope(14, weight: FontWeight.w800, color: Colors.white)),
                  Text(openJobs == 0
                          ? 'No open jobs right now — new ones appear here'
                          : '$openJobs open job${openJobs == 1 ? '' : 's'} near you — send offers',
                      style:
                          SL.manrope(12, color: Colors.white.withValues(alpha: .7))),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration:
                  BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(99)),
              child: Text('$openJobs new',
                  style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  /// The three destinations the bottom nav does not cover. Messages and Services are
  /// already tabs, so they are not repeated here.
  Widget _shortcutRow(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _shortcut(context, Icons.calendar_month_rounded, 'Calendar', Routes.calendar)),
        const SizedBox(width: 10),
        Expanded(child: _shortcut(context, Icons.payments_rounded, 'Earnings', Routes.earnings)),
        const SizedBox(width: 10),
        Expanded(child: _shortcut(context, Icons.workspace_premium_rounded, 'Plan', Routes.subscription)),
      ],
    );
  }

  Widget _shortcut(BuildContext context, IconData icon, String label, String route) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pushNamed(context, route),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: SL.teal.withValues(alpha: .14)),
            boxShadow: SL.floatShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [SL.teal.withValues(alpha: .16), SL.tealBright.withValues(alpha: .08)],
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 21, color: SL.tealDeep),
              ),
              const SizedBox(height: 7),
              Text(label, style: SL.manrope(12, weight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}


