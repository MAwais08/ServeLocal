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

/// 09 — Worker Dashboard (interactive availability toggle).
class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  bool _available = true;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final requestCount = controller.requestCount;
    final confirmed = controller.confirmed;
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
                        children: const [
                          SLStatCell(r'$1,240', 'This month', valueColor: SL.teal),
                          SLStatCell('8', 'Jobs done'),
                          SLStatCell('100%', 'Cash kept', valueColor: SL.green, divider: false),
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
                      SLSectionHeader('Today\'s jobs',
                          size: 16,
                          actionLabel: 'View all',
                          onAction: () => Navigator.pushNamed(context, Routes.workerJobs)),
                      const SizedBox(height: 11),
                      if (confirmed.isEmpty)
                        SLCard(
                          child: Text('No confirmed jobs yet — accepted bookings will show up here.',
                              style: SL.manrope(12.5, color: SL.hint)),
                        )
                      else
                        for (var i = 0; i < confirmed.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _jobCard(context,
                              time: confirmed[i].timeLabel,
                              confirmed: true,
                              title: '${confirmed[i].service} · ${confirmed[i].clientName}',
                              meta: '${confirmed[i].address} · ',
                              amount: '\$${confirmed[i].total.toStringAsFixed(0)}',
                              onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail,
                                  arguments: confirmed[i])),
                        ],
                      const SizedBox(height: 18),
                      _earningsChart(),
                      const SizedBox(height: 14),
                      _jobBoardCard(context),
                      const SizedBox(height: 18),
                      Text('Quick actions', style: SL.sora(16)),
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          Expanded(
                              child: _quickAction(context, Icons.calendar_today_outlined,
                                  'My Calendar', Routes.calendar)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _quickAction(context, Icons.chat_bubble_outline_rounded,
                                  'Messages', Routes.messages,
                                  badge: '2')),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                              child: _quickAction(context, Icons.construction_outlined,
                                  'Services', Routes.servicesPricing)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: _quickAction(context, Icons.credit_card_rounded,
                                  'Subscription', Routes.subscription)),
                        ],
                      ),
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
                  Text('$count new booking request${count == 1 ? '' : 's'}',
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

    final name = user?.name ?? (draft.name.trim().isEmpty ? 'Marcus Johnson' : draft.name.trim());
    final initials = user?.initials ?? 'MJ';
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
                          style: SL.sora(17, color: Colors.white, spacing: -.3)),
                      Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Master Plumber · '),
                          const WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Icon(Icons.star_rounded, size: 11, color: SL.yellow),
                          ),
                          TextSpan(text: ' ${MockData.getWorkerRatingFormatted(name)} (${MockData.getWorkerReviewCount(name)})'),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.manrope(12, color: Colors.white.withValues(alpha: .8)),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _available = !_available),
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
                            color: _available ? SL.greenDot : SL.faint,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(_available ? 'Available' : 'Away',
                            style: SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _jobCard(BuildContext context,
      {required String time,
      required bool confirmed,
      required String title,
      required String meta,
      required String amount,
      VoidCallback? onTap}) {
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(time,
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
              ),
              confirmed ? const SLStatusBadge.confirmed() : const SLStatusBadge.pending(),
            ],
          ),
          const SizedBox(height: 5),
          Text(title, style: SL.manrope(14, weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: meta),
              TextSpan(
                  text: amount,
                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.ink)),
            ]),
            style: SL.manrope(12, color: SL.muted),
          ),
        ],
      ),
    );
  }

  Widget _earningsChart() {
    const barColors = [
      Color(0xFFD9EEF1),
      Color(0xFF9BD4DC),
      Color(0xFFD9EEF1),
      Color(0xFF4FB4C0),
      SL.teal,
      Color(0xFFD9EEF1),
      Color(0xFFEAF2F4),
    ];
    return SLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Earnings this week', style: SL.sora(14))),
              Text(r'$485 total',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < MockData.weekBars.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Container(
                      height: 64 * MockData.weekBars[i],
                      decoration: BoxDecoration(
                        color: barColors[i],
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < MockData.weekDays.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: Text(MockData.weekDays[i],
                      textAlign: TextAlign.center,
                      style: SL.manrope(9.5, weight: FontWeight.w700, color: SL.hint)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _jobBoardCard(BuildContext context) {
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
                  Text('12 open jobs near you — send offers',
                      style:
                          SL.manrope(12, color: Colors.white.withValues(alpha: .7))),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration:
                  BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(99)),
              child: Text('12 new',
                  style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(BuildContext context, IconData icon, String label, String route,
      {String? badge}) {
    return SLCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: () => Navigator.pushNamed(context, route),
      child: Row(
        children: [
          Icon(icon, size: 18, color: SL.teal),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: SL.manrope(12.5, weight: FontWeight.w800))),
          if (badge != null)
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
              child: Text(badge,
                  style: SL.manrope(10, weight: FontWeight.w800, color: Colors.white)),
            ),
        ],
      ),
    );
  }
}
