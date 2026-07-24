import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../routes.dart';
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
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.pushNamed(context, Routes.workerLive);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'One simple plan', subtitle: 'No surprises'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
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
                        const Icon(Icons.lock_outline_rounded, size: 12, color: SL.muted),
                        const SizedBox(width: 5),
                        Text('Secured by Stripe',
                            style: SL.manrope(11, weight: FontWeight.w700, color: SL.muted)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SLFieldLabel('Card number'),
                          SLTextField(
                            controller: _card,
                            icon: Icons.credit_card_rounded,
                            hint: '1234 5678 9012 3456',
                            keyboardType: TextInputType.number,
                            fill: SL.bgSubtle,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(16),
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
                                      hint: 'MM / YY',
                                      keyboardType: TextInputType.datetime,
                                      fill: SL.bgSubtle,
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
                                      hint: '•••',
                                      keyboardType: TextInputType.number,
                                      obscure: true,
                                      fill: SL.bgSubtle,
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
                            hint: 'Full name on card',
                            textCapitalization: TextCapitalization.words,
                            fill: SL.bgSubtle,
                            validator: (v) => Validators.required(v, 'Cardholder name'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SLPrimaryButton('Start My Free Month', loading: _busy, onTap: _start),
                    const SizedBox(height: 10),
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
