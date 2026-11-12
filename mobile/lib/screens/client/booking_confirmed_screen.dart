import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// D — Booking Confirmed. Shows the booking that was just created.
///
/// Matches the Book Now Flow design's "4 · Request Sent (pending)" screen: a
/// resolution screen, not a form step — no header chrome, centered icon
/// badge + status copy on the warm-paper background, then a flat detail
/// card. The "Booking confirmed" branch below isn't part of this redesign;
/// it keeps its existing look, just restyled onto the same paper background.
class BookingConfirmedScreen extends StatelessWidget {
  const BookingConfirmedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<BookingController>().active;
    final pro = booking?.pro;
    if (pro == null) {
      return const Scaffold(
        body: SafeArea(
          child: SLEmptyState(
            icon: Icons.help_outline_rounded,
            title: 'Booking not found',
            subtitle: 'We couldn’t load this booking — head back and try again.',
          ),
        ),
      );
    }
    final firstName = pro.name.split(' ').first;
    final pending = booking?.status == BookingStatus.pending;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 24, color: SL.ink),
                  tooltip: 'Close and return Home',
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, Routes.home, (route) => false),
                ),
              ),
              Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      gradient: pending ? SL.tealButtonGradient : SL.successGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: (pending ? SL.teal : SL.green).withValues(alpha: .4),
                            blurRadius: 32,
                            offset: const Offset(0, 14),
                            spreadRadius: -10),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: 9,
                          left: 15,
                          child: Container(
                            width: 32,
                            height: 18,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.white.withValues(alpha: .38),
                                  Colors.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Icon(pending ? Icons.schedule_send_rounded : Icons.check_rounded,
                            size: 36, color: Colors.white),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(pending ? 'Request sent' : 'Booking confirmed',
                      style: SL.sora(22, weight: FontWeight.w800, spacing: -.4)),
                  const SizedBox(height: 10),
                  if (pending)
                    Text("Awaiting $firstName's confirmation",
                        textAlign: TextAlign.center,
                        style: SL.manrope(13, weight: FontWeight.w700, color: SL.tealText))
                  else
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Ref: '),
                        TextSpan(
                            text: booking?.ref.isNotEmpty == true
                                ? booking!.ref
                                : (booking != null && booking.id.length >= 8
                                    ? '#SL-${booking.id.substring(0, 8).toUpperCase()}'
                                    : '#SL-BOOKING'),
                            style: SL.manrope(13, weight: FontWeight.w800, color: SL.label)),
                      ]),
                      style: SL.manrope(13, color: SL.muted),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(SL.rCard),
                  boxShadow: SL.cardShadowLg,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                      decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: SL.divider))),
                      child: Row(
                        children: [
                          SLAvatar(pro.initials, gradient: pro.gradient, size: 44),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                              Text(pro.trade, style: SL.manrope(12, color: SL.muted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SLKeyValueRow('Service', booking?.service ?? '—'),
                    SLKeyValueRow(
                        'Date & time',
                        booking == null
                            ? '—'
                            : '${booking.dateLabel} · ${booking.timeLabel}'),
                    SLKeyValueRow('Address', booking?.address ?? '—'),
                    SLKeyValueRow(
                      'Est. total',
                      booking == null
                          ? '—'
                          : '~${booking.total.startsWith(r'$') ? booking.total : '\$${booking.total}'} cash',
                      valueColor: SL.teal,
                      divider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              pending
                  ? SLBanner(
                      "You'll be notified when $firstName accepts — they may suggest another time.",
                      bold: 'Awaiting confirmation.',
                      icon: Icons.notifications_active_outlined)
                  : SLBanner('when the job is done. No card needed.',
                      bold: 'Pay $firstName in cash',
                      icon: Icons.account_balance_wallet_outlined,
                      green: true),
              const SizedBox(height: 12),
              SLCard(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                onTap: () {
                  final b = booking;
                  if (b == null) return;
                  final start = b.scheduledAt ?? DateTime.now().add(const Duration(days: 1));
                  final end = start.add(const Duration(hours: 1));
                  final event = Event(
                    title: '${b.service} - ServLocal',
                    description: b.description.isNotEmpty ? b.description : 'ServLocal service booking',
                    location: b.address,
                    startDate: start,
                    endDate: end,
                    allDay: false,
                  );
                  Add2Calendar.addEvent2Cal(event);
                },
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 18, color: SL.label),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Add to Calendar', style: SL.manrope(13.5, weight: FontWeight.w700)),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: SL.faint),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SLPrimaryButton('View Booking',
                  onTap: () => Navigator.pushNamed(context, Routes.bookingDetail)),
              const SizedBox(height: 10),
              SLOutlineButton('Message $firstName',
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade})),
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: () => Navigator.pushNamedAndRemoveUntil(context, Routes.home, (route) => false),
                  child: Text('← Back to Home',
                      style: SL.manrope(13.5, weight: FontWeight.w700, color: SL.muted)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
