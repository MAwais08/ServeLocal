import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// L — Worker · Job Detail. Reads the real Booking passed from
/// worker_jobs_screen.dart; falls back to placeholder content when opened
/// without one (e.g. from the dashboard's still-mock "Today's jobs" flavor card).
class WorkerJobDetailScreen extends StatelessWidget {
  const WorkerJobDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final argBooking = args is Booking ? args : null;
    // Re-derive from the live controller (rather than trusting the frozen nav
    // argument) so status changes made on this screen — e.g. startJob — are
    // reflected immediately instead of requiring a fresh navigation.
    final bookings = context.watch<BookingController>().bookings;
    final b = argBooking == null
        ? null
        : bookings.firstWhere((x) => x.id.isNotEmpty && x.id == argBooking.id, orElse: () => argBooking);
    final clientName = b?.clientName ?? 'Jenna Torres';
    final clientInitials = b?.clientInitials ?? 'JT';
    final service = b?.service ?? 'Kitchen sink leak repair';
    final dateTime = b == null ? 'Tue May 26 · 9:00 AM' : '${b.dateLabel} · ${b.timeLabel}';
    final address = b?.address ?? '142 Market St';
    final description = b?.description ??
        'Leaky pipe under the kitchen sink — dripping constantly. Started yesterday. Needs fix before it warps the cabinet.';
    final payout = b == null ? r'$170 cash' : '\$${b.total.toStringAsFixed(0)} cash';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Job details',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration:
                          const BoxDecoration(color: SL.greenDot, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(b?.status == BookingStatus.inProgress ? 'In Progress' : 'Confirmed',
                        style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  SLCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SLAvatar(clientInitials, gradient: SL.avatarOrange, size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(clientName,
                                  style: SL.manrope(14.5, weight: FontWeight.w800)),
                              Text.rich(
                                TextSpan(children: [
                                  const TextSpan(text: 'Client · '),
                                  const WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Icon(Icons.star_rounded,
                                        size: 11, color: SL.gold),
                                  ),
                                  TextSpan(text: b != null ? ' ${displayClientRating(b)}' : ' 0.0 rating'),
                                ]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SL.manrope(12, color: SL.muted),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'otherUserId': b?.clientId ?? '', 'partnerName': clientName}),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              border: Border.all(color: SL.teal, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.chat_bubble_outline_rounded,
                                size: 17, color: SL.teal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.border, width: 1.4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.call_outlined, size: 17, color: SL.label),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLMapPlaceholder(
                    height: 120,
                    child: Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: SL.teal,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: SL.ctaShadow,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.near_me_outlined, size: 12, color: Colors.white),
                            const SizedBox(width: 5),
                            Text('Get Directions',
                                style: SL.manrope(11, weight: FontWeight.w700, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SLKeyValueRow('Service', service),
                        SLKeyValueRow('Date & time', dateTime),
                        SLKeyValueRow('Address', address),
                        SLKeyValueRow('Your earnings', payout,
                            valueColor: SL.green, divider: false),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SLSectionLabel("Client's description"),
                        const SizedBox(height: 7),
                        Text(
                          description,
                          style: SL.manrope(13, color: SL.body, height: 1.55),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton(
                    (b?.status == BookingStatus.inProgress)
                        ? 'Complete Job & Log Earnings →'
                        : 'Start Job →',
                    onTap: () {
                      if (b != null && b.status != BookingStatus.inProgress) {
                        context.read<BookingController>().startJob(b);
                        slSnack(context, 'Job started! Mark complete when done.');
                      } else {
                        Navigator.pushNamed(context, Routes.completeJob, arguments: b);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
