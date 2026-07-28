import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';
import 'worker_landing_screen.dart';

/// 08b — Choose Your Plan / Payment. Validated card fields gate the trial start.
class WorkerPlanScreen extends StatefulWidget {
  const WorkerPlanScreen({super.key});

  @override
  State<WorkerPlanScreen> createState() => _WorkerPlanScreenState();
}

class _WorkerPlanScreenState extends State<WorkerPlanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _card = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _card.dispose();
    _expiry.dispose();
    _cvv.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final session = context.read<SessionState>();
    setState(() => _busy = true);
    try {
      await AuthService().startMockTrial();
    } catch (_) {}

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
    } else {
      session.setRole(UserRole.pro);
    }

    if (!mounted) return;
    setState(() => _busy = false);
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
              child: Form(
                key: _formKey,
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
                        'Priority search placement',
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
                    Row(
                      children: [
                        Expanded(child: Text('Payment details', style: SL.sora(15))),
                        const Icon(Icons.lock_outline_rounded, size: 13, color: SL.teal),
                        const SizedBox(width: 5),
                        Text('Secured by Stripe',
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.tealDeep)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SLCard(
                      radius: 20,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SLFieldLabel('Card number'),
                          SLTextField(
                            controller: _card,
                            icon: Icons.credit_card_rounded,
                            hint: '1234 5678 9012 3456',
                            keyboardType: TextInputType.number,
                            fill: Colors.white,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(16),
                              CardNumberInputFormatter(),
                            ],
                            validator: Validators.cardNumber,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SLFieldLabel('Expiry'),
                                    SLTextField(
                                      controller: _expiry,
                                      icon: Icons.calendar_today_outlined,
                                      hint: 'MM / YY',
                                      keyboardType: TextInputType.number,
                                      fill: Colors.white,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(4),
                                        ExpiryDateInputFormatter(),
                                      ],
                                      validator: Validators.expiry,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SLFieldLabel('CVV'),
                                    SLTextField(
                                      controller: _cvv,
                                      icon: Icons.lock_outline_rounded,
                                      hint: '•••',
                                      keyboardType: TextInputType.number,
                                      obscure: true,
                                      fill: Colors.white,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(4),
                                      ],
                                      validator: Validators.cvv,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const SLFieldLabel('Cardholder name'),
                          SLTextField(
                            controller: _name,
                            icon: Icons.person_outline_rounded,
                            hint: 'Full name on card',
                            textCapitalization: TextCapitalization.words,
                            fill: Colors.white,
                            inputFormatters: [
                              FilteringTextInputFormatter.deny(RegExp(r'\d')),
                            ],
                            validator: Validators.cardName,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Start My Free Month', loading: _busy, onTap: _start),
                    const SizedBox(height: 12),
                    Center(
                      child: Text('No charge today. Billed \$5/month after trial. Cancel anytime.',
                          style: SL.manrope(11.5, color: SL.hint)),
                    ),
                  ],
                ),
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

