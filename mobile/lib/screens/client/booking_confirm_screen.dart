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

  Widget _buildOverviewRow(IconData icon, String label, String value, {bool isHighlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: SL.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: SL.manrope(11, color: SL.muted)),
              const SizedBox(height: 2),
              Text(
                value,
                style: isHighlight
                    ? SL.sora(13, weight: FontWeight.w700, color: SL.tealDeep)
                    : SL.manrope(13, weight: FontWeight.w600, color: SL.ink),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String title, String amount, {String? caption}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: SL.manrope(13, color: SL.body)),
            if (caption != null) Text(caption, style: SL.manrope(11, color: SL.muted)),
          ],
        ),
        Text(amount, style: SL.sora(13, weight: FontWeight.w700, color: SL.ink)),
      ],
    );
  }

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
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SLAvatar(pro.initials, gradient: pro.gradient, size: 52),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(pro.name,
                                            style: SL.sora(15, weight: FontWeight.w800, color: SL.ink),
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE0F2F1),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.verified_rounded, size: 12, color: SL.tealDeep),
                                            const SizedBox(width: 4),
                                            Text('Verified Pro',
                                                style: SL.sora(10, weight: FontWeight.w800, color: SL.tealDeep)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text('${pro.trade} · ', style: SL.manrope(12, color: SL.muted)),
                                      const Icon(Icons.star_rounded, size: 14, color: SL.amber),
                                      Text(' ${pro.rating}', style: SL.manrope(12, weight: FontWeight.w800, color: SL.ink)),
                                      Text(' (24 reviews)', style: SL.manrope(11.5, color: SL.muted)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: SL.bgSubtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.bolt_rounded, size: 14, color: SL.teal),
                                  const SizedBox(width: 5),
                                  Text('Responds < 30m', style: SL.sora(11, weight: FontWeight.w700, color: SL.tealDeep)),
                                ],
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.shield_outlined, size: 14, color: SL.teal),
                                  const SizedBox(width: 5),
                                  Text('Satisfaction Guarantee', style: SL.manrope(11, weight: FontWeight.w700, color: SL.muted)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.assignment_rounded, size: 18, color: SL.teal),
                                const SizedBox(width: 8),
                                Text('Booking Overview', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                              ],
                            ),
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: SL.bgSubtle,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: SL.border),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.edit_outlined, size: 12, color: SL.teal),
                                    const SizedBox(width: 4),
                                    Text('Edit', style: SL.sora(11, weight: FontWeight.w800, color: SL.teal)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildOverviewRow(Icons.construction_rounded, 'Service', draft.serviceLabel),
                        const Divider(height: 18, thickness: 1, color: SL.border),
                        _buildOverviewRow(Icons.event_available_rounded, 'Date & Time', '${draft.dateLabel} · ${draft.timeLabel}', isHighlight: true),
                        const Divider(height: 18, thickness: 1, color: SL.border),
                        _buildOverviewRow(Icons.location_on_rounded, 'Address', draft.address),
                        const Divider(height: 18, thickness: 1, color: SL.border),
                        _buildOverviewRow(Icons.timer_outlined, 'Est. Duration', '45 min (Standard inspection)'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_balance_wallet_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Pricing Breakdown', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildPriceRow('Visit fee', _money(draft.visitFee), caption: 'On-site inspection & diagnostic'),
                        const SizedBox(height: 10),
                        _buildPriceRow('Repair (est.)', _money(draft.repairEst), caption: 'Parts & labor quote after inspection'),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Platform fee', style: SL.manrope(13, color: SL.body)),
                                Text('Direct cash marketplace', style: SL.manrope(11, color: SL.muted)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text('\$0.00 (0% Fee 🎉)', style: SL.sora(12, weight: FontWeight.w800, color: SL.green)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2F1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Estimated Total', style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                                  const SizedBox(height: 2),
                                  Text('Pay in cash upon completion', style: SL.manrope(11, color: SL.body)),
                                ],
                              ),
                              Text(_money(draft.total), style: SL.sora(18, weight: FontWeight.w800, color: SL.tealDeep)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLBanner(
                    'ServLocal never processes job payments — 100% goes directly to ${pro.name.split(' ').first}.',
                    bold: 'Direct Cash Payment to Worker.',
                    icon: Icons.payments_rounded,
                    green: true,
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton('Send Booking Request', loading: _busy, onTap: _confirm),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      '🔒 Direct booking request · Free to submit · Worker will confirm via chat',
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
