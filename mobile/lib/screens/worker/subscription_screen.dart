import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// X — Worker · My Subscription.
class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});

  static const _billing = [
    ('Jun 15, 2026', r'$5.00'),
    ('May 15, 2026', r'$5.00'),
    ('Apr 15, 2026', r'$5.00'),
  ];

  void _confirmCancel(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Cancel ServLocal Pro?', style: SL.sora(16)),
        content: Text('You\'ll keep Pro access until your next billing date, then drop to the free tier.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep Pro', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              slSnack(context, 'Subscription set to cancel at period end', icon: Icons.info_outline);
            },
            child: Text('Cancel it', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final payment = context.watch<PaymentController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'My Subscription'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  SLCard(
                    radius: 20,
                    padding: const EdgeInsets.all(20),
                    shadow: SL.cardShadowLg,
                    border: Border.all(color: SL.teal.withValues(alpha: .35), width: 1.6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('ServLocal Pro', style: SL.sora(15))),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0x1A22C55E),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                        color: SL.green, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 5),
                                  Text('Active',
                                      style: SL.manrope(11,
                                          weight: FontWeight.w800, color: SL.green)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(r'$5',
                                style:
                                    SL.sora(36, weight: FontWeight.w800, spacing: -1)),
                            const SizedBox(width: 5),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Text('/ month',
                                  style: SL.manrope(13,
                                      weight: FontWeight.w700, color: SL.hint)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 11),
                          decoration: BoxDecoration(
                            color: SL.bgSubtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Next billing date',
                                    style: SL.manrope(12.5, color: SL.muted)),
                              ),
                              Text('July 15, 2026',
                                  style: SL.manrope(13, weight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLBanner("this month — your subscription costs just 0.4% of that.",
                      bold: r"You've earned $1,240",
                      icon: Icons.trending_up_rounded),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Payment method'),
                  const SizedBox(height: 10),
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: payment.brand == 'VISA' ? SL.visa : SL.tealDark,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(payment.brand,
                              style: SL.manrope(10,
                                  weight: FontWeight.w800, color: Colors.white)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('•••• •••• •••• ${payment.last4}',
                              style: SL.manrope(13.5, weight: FontWeight.w700)),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, Routes.updatePayment),
                          child: Text('Update',
                              style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Billing history'),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < _billing.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 15, vertical: 13),
                            decoration: BoxDecoration(
                              border: i == _billing.length - 1
                                  ? null
                                  : const Border(
                                      bottom: BorderSide(color: SL.divider)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_rounded,
                                    size: 15, color: SL.green),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Text(_billing[i].$1,
                                      style:
                                          SL.manrope(13, weight: FontWeight.w700)),
                                ),
                                Text(_billing[i].$2,
                                    style: SL.manrope(13, weight: FontWeight.w800)),
                                const SizedBox(width: 14),
                                Text('Paid',
                                    style: SL.manrope(11.5,
                                        weight: FontWeight.w800, color: SL.green)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: GestureDetector(
                      onTap: () => _confirmCancel(context),
                      child: Text('Cancel subscription',
                          style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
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
