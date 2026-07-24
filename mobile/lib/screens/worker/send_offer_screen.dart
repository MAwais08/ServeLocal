import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Z4 — Worker · Send Offer. Validated price / time / message.
class SendOfferScreen extends StatefulWidget {
  const SendOfferScreen({super.key});

  @override
  State<SendOfferScreen> createState() => _SendOfferScreenState();
}

class _SendOfferScreenState extends State<SendOfferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _price = TextEditingController(text: '95');
  final _time = TextEditingController(text: '45 min');
  final _message = TextEditingController(
      text: 'Hi Jenna! P-trap leaks are my specialty — I can come today at 4 PM and have it fixed within the hour. Price includes parts.');
  bool _busy = false;

  @override
  void dispose() {
    _price.dispose();
    _time.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() => _busy = false);
    slSnack(context, 'Offer sent to Jenna');
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Send an offer'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    SLCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kitchen sink leak repair', style: SL.manrope(14.5, weight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text('Jenna T. · ', style: SL.manrope(12, color: SL.muted)),
                              const Icon(Icons.star_rounded, size: 11, color: SL.gold),
                              Expanded(
                                child: Text(' 5.0 · Market St area · 1.2 mi',
                                    style: SL.manrope(12, color: SL.muted)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Row(
                            children: [
                              const Icon(Icons.lock_outline_rounded, size: 12, color: SL.hint),
                              const SizedBox(width: 8),
                              Text('Exact address shared after she accepts',
                                  style: SL.manrope(11.5, color: SL.hint)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SLSectionLabel('Your offer'),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SLFieldLabel('Your price'),
                              SLTextField(
                                controller: _price,
                                prefixText: '\$ ',
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                validator: (v) => Validators.amount(v, 'Price'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SLFieldLabel('Est. time'),
                              SLTextField(
                                controller: _time,
                                hint: 'e.g. 45 min',
                                validator: (v) => Validators.required(v, 'Time'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Message to Jenna'),
                    SLTextField(
                      controller: _message,
                      hint: 'Introduce yourself and your quote…',
                      maxLines: 3,
                      validator: (v) => Validators.minLength(v, 10, 'Message'),
                    ),
                    const SizedBox(height: 16),
                    const SLBanner('Jenna pays you directly in cash — no commission taken.',
                        bold: 'You keep 100%.',
                        icon: Icons.account_balance_wallet_outlined,
                        green: true),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Send Offer', loading: _busy, onTap: _send),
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
