import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// X — Worker · My Subscription. All billing state comes from
/// `/api/subscriptions/*` via [PaymentController]; card changes and payment
/// happen on Stripe's hosted pages.
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PaymentController>().load();
        context.read<BookingController>().loadBookings();
      }
    });
  }

  ({String label, Color color}) _badge(SubscriptionStatus status) => switch (status) {
        SubscriptionStatus.inactive => (label: 'Inactive', color: SL.hint),
        SubscriptionStatus.trialing => (label: 'Trial', color: SL.teal),
        SubscriptionStatus.active => (label: 'Active', color: SL.green),
        SubscriptionStatus.pastDue => (label: 'Past due', color: SL.amber),
        SubscriptionStatus.canceled => (label: 'Canceled', color: SL.red),
      };

  Future<void> _confirmCancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
        title: Text('Cancel ServLocal Pro?', style: SL.sora(16)),
        content: Text(
            'You\'ll keep Pro access until your next billing date, then your profile is hidden from search until you resubscribe.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Keep Pro',
                style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Cancel it',
                style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final controller = context.read<PaymentController>();
    final ok = await controller.cancel();
    if (!context.mounted) return;
    if (ok) {
      slSnack(context, 'Subscription set to cancel at period end', icon: Icons.info_outline);
    } else {
      slSnack(context, controller.errorMessage ?? 'Could not cancel the subscription',
          icon: Icons.error_outline);
    }
  }

  Future<void> _openBilling(BuildContext context) async {
    final controller = context.read<PaymentController>();
    final ok = await controller.openStripe(portal: true);
    if (!ok && context.mounted) {
      slSnack(context, controller.errorMessage ?? 'Could not open billing', icon: Icons.error_outline);
    }
  }

  // Debug builds only — the backend does not mount mock-trial in production.
  Future<void> _startTrial(BuildContext context) async {
    final controller = context.read<PaymentController>();
    final ok = await controller.startMockTrial();
    if (!context.mounted) return;
    if (ok) {
      slSnack(context, 'Trial started — you have 30 days of Pro');
    } else {
      slSnack(context, controller.errorMessage ?? 'Could not start the trial',
          icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = context.watch<PaymentController>();
    final badge = _badge(payment.status);
    final now = DateTime.now();
    final bookings = context.watch<BookingController>().bookings;
    double earningsThisMonth = 0;
    for (final b in bookings) {
      final completed = b.status == BookingStatus.past || b.status == BookingStatus.awaitingClientReview;
      final inMonth = b.scheduledAt != null &&
          b.scheduledAt!.year == now.year &&
          b.scheduledAt!.month == now.month;
      if (!completed || !inMonth) continue;
      earningsThisMonth += b.cashReceived ??
          double.tryParse(b.total.replaceAll(RegExp(r'[^\d.]'), '')) ??
          0;
    }
    final subPercent = earningsThisMonth > 0 ? (5 / earningsThisMonth * 100) : 0.0;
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
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: badge.color.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                        color: badge.color, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(badge.label,
                                      style: SL.manrope(11,
                                          weight: FontWeight.w800, color: badge.color)),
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
                                style: SL.sora(36, weight: FontWeight.w800, spacing: -1)),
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
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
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
                              Text(payment.nextBillingLabel ?? '—',
                                  style: SL.manrope(13, weight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (earningsThisMonth > 0)
                    SLBanner(
                        "this month — your subscription costs just ${subPercent.toStringAsFixed(1)}% of that.",
                        bold: "You've earned \$${earningsThisMonth.toStringAsFixed(0)}",
                        icon: Icons.trending_up_rounded),
                  if (earningsThisMonth > 0) const SizedBox(height: 20),
                  const SLSectionLabel('Payment method'),
                  const SizedBox(height: 10),
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 16, color: SL.teal),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Added on Stripe’s secure page at checkout',
                              style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.muted)),
                        ),
                        GestureDetector(
                          onTap: () => _openBilling(context),
                          child: Text('Update',
                              style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Billing history'),
                  const SizedBox(height: 10),
                  _billingHistory(payment),
                  const SizedBox(height: 20),
                  if (payment.status == SubscriptionStatus.inactive ||
                      payment.status == SubscriptionStatus.canceled) ...[
                    SLPrimaryButton('Subscribe — \$5/month',
                        onTap: () => Navigator.pushNamed(context, Routes.workerPlan)),
                    if (!kReleaseMode) ...[
                      const SizedBox(height: 8),
                      SLOutlineButton('Skip payment (debug build only)', onTap: () => _startTrial(context)),
                    ],
                  ] else if (payment.status == SubscriptionStatus.trialing ||
                      payment.status == SubscriptionStatus.active ||
                      payment.status == SubscriptionStatus.pastDue)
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

  Widget _billingHistory(PaymentController payment) {
    if (payment.isLoading && payment.invoices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator(color: SL.teal)),
      );
    }
    if (payment.invoices.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: SL.cardShadow,
        ),
        child: Column(
          children: [
            const Icon(Icons.receipt_long_outlined, size: 22, color: SL.hint),
            const SizedBox(height: 8),
            Text(
              "No invoices yet — they'll appear here once billing starts.",
              textAlign: TextAlign.center,
              style: SL.manrope(12.5, color: SL.muted, height: 1.4),
            ),
          ],
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: SL.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < payment.invoices.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              decoration: BoxDecoration(
                border: i == payment.invoices.length - 1
                    ? null
                    : const Border(bottom: BorderSide(color: SL.divider)),
              ),
              child: Row(
                children: [
                  Icon(payment.invoices[i].paid ? Icons.check_rounded : Icons.schedule_rounded,
                      size: 15, color: payment.invoices[i].paid ? SL.green : SL.hint),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(payment.invoices[i].dateLabel,
                        style: SL.manrope(13, weight: FontWeight.w700)),
                  ),
                  Text(payment.invoices[i].amountLabel,
                      style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(width: 14),
                  Text(
                    payment.invoices[i].paid
                        ? 'Paid'
                        : '${payment.invoices[i].status[0]}${payment.invoices[i].status.substring(1).toLowerCase()}',
                    style: SL.manrope(11.5,
                        weight: FontWeight.w800,
                        color: payment.invoices[i].paid ? SL.green : SL.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
