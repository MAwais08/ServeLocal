import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'worker_landing_screen.dart';

/// 08b — Choose Your Plan. The worker starts the plan on Stripe's hosted
/// checkout page in the browser; the app never collects card details. When the
/// app comes back to the foreground it re-reads the subscription, which the
/// Stripe webhook has updated, and moves on once it is trialing or active.
class WorkerPlanScreen extends StatefulWidget {
  const WorkerPlanScreen({super.key});

  @override
  State<WorkerPlanScreen> createState() => _WorkerPlanScreenState();
}

class _WorkerPlanScreenState extends State<WorkerPlanScreen> with WidgetsBindingObserver {
  bool _busy = false;
  bool _openedCheckout = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedCheckout) _checkActivated();
  }

  Future<void> _start() async {
    final payment = context.read<PaymentController>();
    setState(() => _busy = true);
    final ok = await payment.openStripe(portal: false);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _openedCheckout = ok;
    });
    if (!ok) slSnack(context, payment.errorMessage ?? 'Could not open checkout', icon: Icons.error_outline);
  }

  Future<void> _devSkipPayment() async {
    final payment = context.read<PaymentController>();
    setState(() => _busy = true);
    final ok = await payment.startMockTrial();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      slSnack(context, payment.errorMessage ?? 'Could not start trial', icon: Icons.error_outline);
      return;
    }
    await _checkActivated();
  }

  Future<void> _checkActivated() async {
    final payment = context.read<PaymentController>();
    await payment.load();
    if (!mounted) return;
    final live = payment.status == SubscriptionStatus.trialing || payment.status == SubscriptionStatus.active;
    if (!live) {
      slSnack(context, 'Payment not confirmed yet — finish checkout, then come back.', icon: Icons.info_outline);
      return;
    }

    final session = context.read<SessionState>();
    final user = session.user;
    if (user != null) {
      session.adopt(AppUser(
        id: user.id,
        name: user.name,
        email: user.email,
        phone: user.phone,
        role: UserRole.pro,
        location: user.location,
        avatarUrl: user.avatarUrl,
      ));
    }
    Navigator.pushNamed(context, Routes.workerLive);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            SLHeader(
              title: 'One simple plan',
              subtitle: 'No surprises',
              radius: 28,
              bottom: Row(
                children: [
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 5),
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 5),
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 5),
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Step 4 of 4',
                      style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                children: [
                  PlanCard(
                    badge: 'FIRST MONTH FREE',
                    showPro: true,
                    features: const [
                      'Unlimited job bookings',
                      'Verified profile badge',
                      'ID & insurance verification',
                    ],
                    extra: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                      decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(12)),
                      child: Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'Commission apps take '),
                          TextSpan(
                              text: '15–30% per job',
                              style: SL.manrope(12, weight: FontWeight.w800, color: SL.redDark)),
                          const TextSpan(text: '. On ServLocal, \$5/month is all you ever pay.'),
                        ]),
                        style: SL.manrope(12, color: SL.body, height: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SLCard(
                    radius: 20,
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 20, color: SL.teal),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            "You'll add your card on Stripe's secure page. "
                            'ServLocal never sees or stores your card details.',
                            style: SL.manrope(12.5, color: SL.body, height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton(
                    _openedCheckout ? 'Reopen checkout' : 'Start My Free Month',
                    loading: _busy,
                    onTap: _start,
                  ),
                  if (_openedCheckout) ...[
                    const SizedBox(height: 10),
                    SLOutlineButton("I've finished checkout", onTap: _busy ? null : _checkActivated),
                  ],
                  if (!kReleaseMode) ...[
                    const SizedBox(height: 10),
                    SLOutlineButton('Skip payment (debug build only)', onTap: _busy ? null : _devSkipPayment),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: Text('No charge today. Billed \$5/month after trial. Cancel anytime.',
                        style: SL.manrope(11.5, color: SL.hint)),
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

class _ProgressSegment extends StatelessWidget {
  const _ProgressSegment({required this.filled});
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: filled ? SL.tealSoft : Colors.white.withValues(alpha: .22),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}
