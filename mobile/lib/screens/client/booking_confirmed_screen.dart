import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// D — Booking Confirmed. Shows the booking that was just created.
class BookingConfirmedScreen extends StatelessWidget {
  const BookingConfirmedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<BookingController>().active;
    final pro = booking?.pro ?? MockData.marcus;
    final firstName = pro.name.split(' ').first;
    final pending = booking?.status == BookingStatus.pending;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
            children: [
              Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      gradient: pending ? SL.headerGradient : SL.successGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: (pending ? SL.teal : SL.green).withValues(alpha: .5),
                            blurRadius: 30,
                            offset: const Offset(0, 12),
                            spreadRadius: -10),
                      ],
                    ),
                    child: Icon(pending ? Icons.schedule_send_rounded : Icons.check_rounded,
                        size: 38, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Text(pending ? 'Request sent' : 'Booking confirmed',
                      style: SL.sora(23, weight: FontWeight.w800, spacing: -.5)),
                  const SizedBox(height: 6),
                  if (pending)
                    Text("Awaiting $firstName's confirmation",
                        textAlign: TextAlign.center,
                        style: SL.manrope(13, weight: FontWeight.w700, color: SL.tealText))
                  else
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Ref: '),
                        TextSpan(
                            text: booking?.ref ?? '#SL-2026-4891',
                            style: SL.manrope(13, weight: FontWeight.w800, color: SL.label)),
                      ]),
                      style: SL.manrope(13, color: SL.muted),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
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
                    SLKeyValueRow(
                        'Date & time',
                        booking == null
                            ? 'Tue May 26 · 9:00 AM'
                            : '${booking.dateLabel} · ${booking.timeLabel}'),
                    SLKeyValueRow('Address', booking?.address ?? '142 Market St'),
                    SLKeyValueRow('Service', booking?.service ?? 'Sink leak repair'),
                    SLKeyValueRow(
                      'Est. total',
                      booking == null
                          ? r'~$170 cash'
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
                onTap: () => slSnack(context, 'Added to your calendar', icon: Icons.event_available_outlined),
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
