import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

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
    final status = booking?.status ?? BookingStatus.confirmed;
    final (statusLabel, statusColor) = switch (status) {
      BookingStatus.confirmed => ('Confirmed', SL.greenDot),
      BookingStatus.inProgress => ('In Progress', SL.tealBright),
      BookingStatus.awaitingClientReview || BookingStatus.past => ('Completed', SL.greenDot),
      BookingStatus.pending => ('Pending', SL.yellow),
      BookingStatus.proposed => ('Proposed', SL.amber),
      BookingStatus.declined => (booking?.cancelledBy == 'CLIENT' ? 'Cancelled' : 'Declined', SL.red),
      BookingStatus.expired => ('Expired', SL.faint),
    };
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
                          color: statusColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(statusLabel,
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
                            text: booking?.ref.isNotEmpty == true
                                ? booking!.ref
                                : (booking != null && booking.id.length >= 8
                                    ? '#SL-${booking.id.substring(0, 8).toUpperCase()}'
                                    : '#SL-BOOKING'),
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
                          onTap: () async {
                            final status = booking?.status;
                            if (status != BookingStatus.confirmed && status != BookingStatus.inProgress) {
                              slSnack(context, 'Calling is available once booking is accepted', icon: Icons.info_outline);
                              return;
                            }
                            final phone = pro.phone;
                            if (phone == null || phone.trim().isEmpty) {
                              slSnack(context, 'No phone number available for this pro', icon: Icons.phone_disabled_outlined);
                              return;
                            }
                            final uri = Uri.parse('tel:${phone.trim()}');
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri);
                            } else {
                              if (context.mounted) slSnack(context, 'Could not open phone dialer', icon: Icons.error_outline);
                            }
                          },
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
                              : ((double.tryParse(booking.total.toStringAsFixed(0)) ?? 0) > 0
                                  ? '~\$${booking.total.toStringAsFixed(0)} cash'
                                  : 'Agreed with the pro, paid in cash'),
                          valueColor: SL.teal,
                          divider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // No drawn map (it was a placeholder); the address opens in the real Maps app instead.
                  GestureDetector(
                    onTap: () async {
                      final addr = booking?.address ?? '';
                      if (addr.isEmpty) return;
                      final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(addr)}');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } else if (context.mounted) {
                        slSnack(context, 'Could not open maps', icon: Icons.error_outline);
                      }
                    },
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
                          const Icon(Icons.location_on_outlined, size: 18, color: SL.tealDeep),
                          const SizedBox(width: 8),
                          Text('Open address in Maps', style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.tealDeep)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (booking?.status == BookingStatus.proposed) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDF0DC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: SL.amber.withValues(alpha: .3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: const Icon(Icons.schedule_rounded, size: 16, color: SL.amber),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              '${pro.name.split(' ').first} proposed a new time',
                              style: SL.sora(12.5, weight: FontWeight.w800, color: SL.ink),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(context, Routes.bookingProposal),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('View Update', style: SL.manrope(12, weight: FontWeight.w800, color: SL.amber)),
                                const SizedBox(width: 2),
                                const Icon(Icons.arrow_forward_rounded, size: 14, color: SL.amber),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (status == BookingStatus.pending || status == BookingStatus.confirmed) ...[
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
        title: Text('Cancel this booking?', style: SL.sora(16)),
        content: Text('Free cancellation applies up to 2 hours before the appointment.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep it', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (booking == null) return;
              final ok = await context.read<BookingController>().cancel(booking);
              if (!context.mounted) return;
              if (ok) {
                slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
              } else {
                slSnack(context, 'Couldn\u2019t cancel this booking.', icon: Icons.error_outline);
              }
            },
            child: Text('Cancel booking', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
  }
}
