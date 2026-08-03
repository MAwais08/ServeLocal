import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 04c — Booking · Review & Confirm (cash). Reads the accumulated draft and
/// submits it through the BookingController on confirm.
class BookingConfirmScreen extends StatefulWidget {
  const BookingConfirmScreen({super.key});

  @override
  State<BookingConfirmScreen> createState() => _BookingConfirmScreenState();
}

class _BookingConfirmScreenState extends State<BookingConfirmScreen> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    final session = context.read<SessionState>();
    final controller = context.read<BookingController>();
    final clientName = (session.user?.name.trim().isNotEmpty == true) ? session.user!.name : 'Jenna Torres';
    try {
      final newBooking = await controller.submitBooking(controller.draft, clientName: clientName);
      if (!mounted) return;
      slSnack(context, 'Booking confirmed with ${newBooking.pro.name}!');
      Navigator.pushNamedAndRemoveUntil(
          context, Routes.myBookings, (route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        slSnack(
          context,
          'Failed to submit booking: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline,
        );
      }
    }
  }

  String _money(double v) => '\$${v.toStringAsFixed(0)}';

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<BookingController>().draft;
    final pro = draft.pro ?? MockData.marcus;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Review & confirm',
              subtitle: 'Step 3 of 3 · Summary',
              bottom: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  SLCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SLAvatar(pro.initials, gradient: pro.gradient, size: 46),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pro.name, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                            Row(
                              children: [
                                Text('${pro.trade} · ', style: SL.manrope(12, color: SL.muted)),
                                const Icon(Icons.star_rounded, size: 13, color: SL.amber),
                                Text(' ${pro.rating}', style: SL.manrope(12, weight: FontWeight.w700, color: SL.ink)),
                              ],
                            ),
                          ],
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
                        SLKeyValueRow('Service', draft.serviceLabel),
                        SLKeyValueRow('Date & time', '${draft.dateLabel} · ${draft.timeLabel}'),
                        SLKeyValueRow('Address', draft.address),
                        const SLKeyValueRow('Est. duration', '45 min', divider: false),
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
                        SLKeyValueRow('Visit fee', _money(draft.visitFee)),
                        SLKeyValueRow('Repair (est.)', _money(draft.repairEst)),
                        const SLKeyValueRow('Platform fee', r'$0.00', valueColor: SL.green),
                        Container(
                          color: const Color(0xFFFAFCFC),
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Estimated total',
                                    style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                              ),
                              Text(_money(draft.total),
                                  style: SL.sora(16, weight: FontWeight.w800, color: SL.teal)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLBanner(
                    'ServLocal never touches your payment — 100% goes to the pro.',
                    bold: 'Pay in cash, directly to ${pro.name.split(' ').first}.',
                    icon: Icons.account_balance_wallet_outlined,
                    green: true,
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton('Send Booking Request', loading: _busy, onTap: _confirm),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      '${pro.name.split(' ').first} reviews and confirms your request — '
                      'they may also suggest a time that works better.',
                      textAlign: TextAlign.center,
                      style: SL.manrope(11.5, color: SL.hint, height: 1.5),
                    ),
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
