import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../widgets/common.dart';

/// My Subscription → Update payment method.
///
/// This app never collects a card number, expiry or CVV — doing so would drag
/// the business into PCI-DSS scope. When Stripe checkout lands (A3b) the worker
/// enters their card on Stripe's hosted page and this screen will open it.
/// Until then it just explains that.
class UpdatePaymentScreen extends StatelessWidget {
  const UpdatePaymentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(
              title: 'Payment method',
              subtitle: 'For your \$5/mo subscription',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_outline_rounded, size: 28, color: SL.teal),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Card setup arrives with Stripe checkout',
                    textAlign: TextAlign.center,
                    style: SL.sora(17, weight: FontWeight.w800, color: SL.ink),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "You'll add and change your card on Stripe's own secure page — "
                    "ServLocal never sees or stores your card number, expiry or CVV. "
                    "That page isn't wired up yet; your subscription status and "
                    "invoices above are already live.",
                    textAlign: TextAlign.center,
                    style: SL.manrope(13, color: SL.body, height: 1.6),
                  ),
                  const SizedBox(height: 20),
                  const SLBanner(
                    "Keeping card details off our servers is what keeps ServLocal out of PCI-DSS scope.",
                    bold: 'Why no card form?',
                    icon: Icons.verified_user_outlined,
                  ),
                  const SizedBox(height: 22),
                  SLPrimaryButton('Back to subscription', onTap: () => Navigator.maybePop(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
