import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// L — Worker · Job Detail. Reads the real Booking passed from
/// worker_jobs_screen.dart; falls back to placeholder content when opened
/// without one.
class WorkerJobDetailScreen extends StatefulWidget {
  const WorkerJobDetailScreen({super.key});

  @override
  State<WorkerJobDetailScreen> createState() => _WorkerJobDetailScreenState();
}

class _WorkerJobDetailScreenState extends State<WorkerJobDetailScreen> {
  bool _starting = false;

  static bool _isActive(BookingStatus? status) =>
      status == null || status == BookingStatus.confirmed || status == BookingStatus.inProgress;

  static String _statusLabel(BookingStatus? status) => switch (status) {
        BookingStatus.inProgress => 'In Progress',
        BookingStatus.pending => 'Pending',
        BookingStatus.proposed => 'New time proposed',
        BookingStatus.declined => 'Cancelled',
        BookingStatus.awaitingClientReview => 'Awaiting review',
        BookingStatus.past => 'Completed',
        BookingStatus.expired => 'Expired',
        _ => 'Confirmed',
      };

  Future<void> _makeCall(String? phone, BookingStatus? status) async {
    if (status != BookingStatus.confirmed && status != BookingStatus.inProgress) {
      slSnack(context, 'Calling is available once booking is accepted', icon: Icons.info_outline);
      return;
    }
    if (phone == null || phone.trim().isEmpty) {
      slSnack(context, 'No phone number available', icon: Icons.phone_disabled_outlined);
      return;
    }
    final uri = Uri.parse('tel:${phone.trim()}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) slSnack(context, 'Could not open phone dialer', icon: Icons.error_outline);
    }
  }

  Future<void> _getDirections(String address) async {
    if (address.trim().isEmpty) return;
    final q = Uri.encodeComponent(address.trim());
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$q');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) slSnack(context, 'Could not open maps', icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final argBooking = args is Booking ? args : null;
    final bookings = context.watch<BookingController>().bookings;
    final b = argBooking == null
        ? null
        : bookings.firstWhere((x) => x.id.isNotEmpty && x.id == argBooking.id, orElse: () => argBooking);
    final clientName = b?.clientName ?? 'Client';
    final clientInitials = b?.clientInitials ?? 'C';
    final service = b?.service ?? '—';
    final dateTime = b == null ? '—' : '${b.dateLabel} · ${b.timeLabel}';
    final address = b?.address ?? '—';
    final description = b?.description ?? '';
    final priced = b != null && (double.tryParse(b.total.toStringAsFixed(0)) ?? 0) > 0;
    final payout = b == null ? '—' : (priced ? '\$${b.total.toStringAsFixed(0)} cash' : 'Set when you finish');
    // The server only lets a job start from one hour before its time; show that instead of a button that fails.
    final startsAt = b?.scheduledAt;
    final tooEarly = b != null &&
        b.status == BookingStatus.confirmed &&
        startsAt != null &&
        startsAt.isAfter(DateTime.now().add(const Duration(hours: 1)));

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
                      decoration: BoxDecoration(
                          color: _isActive(b?.status) ? SL.greenDot : SL.faint, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(_statusLabel(b?.status),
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
                        GestureDetector(
                          onTap: () => _makeCall(b?.pro.phone, b?.status),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              border: Border.all(color: SL.border, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.call_outlined, size: 17, color: SL.label),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // No drawn map: a made-up pin and route say nothing true. The address opens in the real Maps app.
                  GestureDetector(
                    onTap: () => _getDirections(address),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: SL.teal.withValues(alpha: .35), width: 1.4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.near_me_outlined, size: 18, color: SL.tealDeep),
                          const SizedBox(width: 8),
                          Text('Get directions', style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.tealDeep)),
                        ],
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
                        if ((b?.accessNotes ?? '').trim().isNotEmpty) SLKeyValueRow('Access notes', b!.accessNotes!.trim()),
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
                  // Only a confirmed or running job can be started or completed; a booking
                  // opened from a notification may already be cancelled, completed or pending.
                  if (tooEarly)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: SL.teal.withValues(alpha: .2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.schedule_rounded, size: 20, color: SL.tealDeep),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'You can start this job from one hour before it, on ${b.dateLabel} at ${b.timeLabel}.',
                              style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.tealDeep, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (b == null || _isActive(b.status))
                  SLPrimaryButton(
                    (b?.status == BookingStatus.inProgress)
                        ? 'Complete Job & Log Earnings →'
                        : 'Start Job →',
                    loading: _starting,
                    onTap: () async {
                      if (b != null && b.status != BookingStatus.inProgress) {
                        if (_starting) return;
                        setState(() => _starting = true);
                        try {
                          await context.read<BookingController>().startJob(b);
                          if (context.mounted) {
                            slSnack(context, 'Job started! Mark complete when done.');
                          }
                        } catch (e) {
                          if (context.mounted) {
                            final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
                            slSnack(context, msg, icon: Icons.error_outline);
                          }
                        } finally {
                          if (mounted) setState(() => _starting = false);
                        }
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
