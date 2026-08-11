import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Q — Booking Detail. Shows the active (just-booked or selected) booking.
class BookingDetailScreen extends StatelessWidget {
  const BookingDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<BookingController>().active;
    final pro = booking?.pro ?? MockData.marcus;
    final confirmed = booking == null || booking.status == BookingStatus.confirmed;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Booking details',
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
                          color: confirmed ? SL.greenDot : SL.yellow, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(confirmed ? 'Confirmed' : 'Pending',
                        style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  Center(
                    child: Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Ref: '),
                        TextSpan(
                            text: booking?.ref ?? '#SL-2026-4891',
                            style: SL.manrope(12, weight: FontWeight.w800, color: SL.label)),
                      ]),
                      style: SL.manrope(12, color: SL.hint),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SLCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SLAvatar(pro.initials, gradient: pro.gradient, size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pro.name, style: SL.manrope(14.5, weight: FontWeight.w800)),
                              Row(
                                children: [
                                  Text('${pro.trade} · ', style: SL.manrope(12, color: SL.muted)),
                                  const Icon(Icons.star_rounded, size: 12, color: SL.gold),
                                  Text(pro.rating, style: SL.manrope(12, color: SL.muted)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(
                            context,
                            Routes.chat,
                            arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade},
                          ),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              border: Border.all(color: SL.teal, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.chat_bubble_outline_rounded, size: 17, color: SL.teal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => slSnack(context, 'Calling ${pro.name.split(' ').first}…', icon: Icons.call_outlined),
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
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SLKeyValueRow('Service', booking?.service ?? 'Kitchen sink leak repair'),
                        SLKeyValueRow(
                            'Date & time',
                            booking == null
                                ? 'Tue May 26 · 9:00 AM'
                                : '${booking.dateLabel} · ${booking.timeLabel}'),
                        SLKeyValueRow('Address', booking?.address ?? '142 Market St'),
                        SLKeyValueRow(
                          'Est. total',
                          booking == null ? r'~$170 cash' : '~\$${booking.total.toStringAsFixed(0)} cash',
                          valueColor: SL.teal,
                          divider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLMapPlaceholder(
                    height: 130,
                    child: Positioned(
                      left: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: SL.cardShadow,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 12, color: SL.teal),
                            const SizedBox(width: 5),
                            Text(booking?.address ?? '142 Market St, San Francisco',
                                style: SL.manrope(11, weight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (booking?.status == BookingStatus.proposed) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2F1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: SL.teal.withValues(alpha: .3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.edit_calendar_rounded, size: 18, color: SL.tealDeep),
                              const SizedBox(width: 8),
                              Text('Reschedule Requested', style: SL.sora(14, weight: FontWeight.w800, color: SL.tealDeep)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(text: '${pro.name.split(' ').first} suggested a new time: '),
                              TextSpan(
                                  text: '${booking?.proposedDate} · ${booking?.proposedTime}',
                                  style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
                            ]),
                            style: SL.manrope(12.5, color: SL.body, height: 1.45),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    if (booking != null) {
                                      context.read<BookingController>().acceptProposal(booking);
                                      slSnack(context, 'Booking confirmed for ${booking.timeLabel}');
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: SL.teal,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: SL.cardShadow,
                                    ),
                                    child: Text('Accept New Time', style: SL.sora(12.5, weight: FontWeight.w800, color: Colors.white)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    if (booking != null) {
                                      context.read<BookingController>().declineProposal(booking);
                                      slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 11),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      border: Border.all(color: SL.redBorder, width: 1.4),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text('Cancel Booking', style: SL.sora(12.5, weight: FontWeight.w800, color: SL.redDark)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    GestureDetector(
                      onTap: () => _confirmCancel(context, booking),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: SL.redBorder, width: 1.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('Cancel Booking', style: SL.sora(13, color: SL.redDark)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 13),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded, size: 15, color: SL.hint),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Free cancellation up to 2 hours before the appointment.',
                            style: SL.manrope(12, color: SL.muted, height: 1.5)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmCancel(BuildContext context, Booking? booking) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Cancel this booking?', style: SL.sora(16)),
        content: Text('Free cancellation applies up to 2 hours before the appointment.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep it', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () {
              if (booking != null) context.read<BookingController>().cancel(booking);
              Navigator.pop(ctx);
              slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
            },
            child: Text('Cancel booking', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
  }
}
