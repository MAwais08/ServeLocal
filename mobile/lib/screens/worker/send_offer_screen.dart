import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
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
  final _price = TextEditingController();
  final _time = TextEditingController(text: '45 min');
  final _message = TextEditingController(
      text: 'Hi! I am available to help with this task — I can come today and have it fixed. Price includes all parts.');
  bool _busy = false;
  bool _showPriceError = false;

  @override
  void dispose() {
    _price.dispose();
    _time.dispose();
    _message.dispose();
    super.dispose();
  }

  int _parseMinutes(String raw) {
    final match = RegExp(r'(\d+)').firstMatch(raw);
    if (match != null) {
      return int.parse(match.group(1)!);
    }
    return 45;
  }

  Future<void> _send(JobPost? targetJob) async {
    if (_busy) return;
    final jobId = targetJob?.id ?? '';
    final rawPrice = _price.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final priceVal = double.tryParse(rawPrice);

    if (rawPrice.isEmpty) {
      setState(() => _showPriceError = true);
      slSnack(context, 'Please enter your price', icon: Icons.error_outline);
      return;
    }
    if (priceVal == null || priceVal <= 0) {
      setState(() => _showPriceError = true);
      slSnack(context, 'Please enter a valid price', icon: Icons.error_outline);
      return;
    }
    if (targetJob != null && targetJob.budgetMin != null && priceVal < targetJob.budgetMin!) {
      setState(() => _showPriceError = true);
      slSnack(context, 'Offer price cannot be less than \$${targetJob.budgetMin!.toInt()}', icon: Icons.error_outline);
      return;
    }
    if (targetJob != null && targetJob.budgetMax != null && priceVal > targetJob.budgetMax!) {
      setState(() => _showPriceError = true);
      slSnack(context, 'Offer price cannot be greater than \$${targetJob.budgetMax!.toInt()}', icon: Icons.error_outline);
      return;
    }
    if (_time.text.trim().isEmpty) {
      slSnack(context, 'Please enter estimated time', icon: Icons.error_outline);
      return;
    }
    if (_message.text.trim().length < 10) {
      slSnack(context, 'Please enter a message for the client (at least 10 characters)', icon: Icons.error_outline);
      return;
    }

    final minsVal = _parseMinutes(_time.text);

    FocusScope.of(context).unfocus();
    setState(() {
      _showPriceError = false;
      _busy = true;
    });

    try {
      if (jobId.isNotEmpty) {
        await context.read<JobController>().sendOffer(
              jobId,
              price: priceVal,
              estimatedMinutes: minsVal,
              message: _message.text.trim(),
            );
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (!mounted) return;
      slSnack(context, 'Offer sent to client');
      Navigator.maybePop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, 'Failed to send offer: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}', icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final routeArgs = ModalRoute.of(context)?.settings.arguments;
    final selectedJob = routeArgs is JobPost ? routeArgs : context.watch<JobController>().current;
    final jobTitle = selectedJob?.title ?? 'Kitchen sink leak repair';
    final jobLocation = selectedJob?.location ?? 'Market St area';

    final rawPrice = _price.text.replaceAll(RegExp(r'[^0-9.]'), '');
    final priceVal = double.tryParse(rawPrice);
    final isPriceOut = priceVal != null &&
        selectedJob != null &&
        ((selectedJob.budgetMin != null && priceVal < selectedJob.budgetMin!) ||
            (selectedJob.budgetMax != null && priceVal > selectedJob.budgetMax!));
    final isPriceErr = _showPriceError || isPriceOut;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Send an offer', showBack: true),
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
                          Text(jobTitle, style: SL.manrope(14.5, weight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined, size: 12, color: SL.muted),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(jobLocation, style: SL.manrope(12, color: SL.muted)),
                              ),
                            ],
                          ),
                          if (selectedJob != null &&
                              (selectedJob.budgetMin != null || selectedJob.budgetMax != null || selectedJob.budget.isNotEmpty)) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: SL.teal.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.payments_outlined, size: 13, color: SL.teal),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Client Budget: ${selectedJob.budget}',
                                    style: SL.manrope(12, weight: FontWeight.w700, color: SL.tealDeep),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 9),
                          Row(
                            children: [
                              const Icon(Icons.lock_outline_rounded, size: 12, color: SL.hint),
                              const SizedBox(width: 8),
                              Text('Exact address shared after client accepts offer',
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
                                hint: '95',
                                hasError: isPriceErr,
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                onChanged: (_) => setState(() {}),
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
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Message to client'),
                    SLTextField(
                      controller: _message,
                      hint: 'Introduce yourself and your quote…',
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    const SLBanner('Client pays you directly in cash — no commission taken.',
                        bold: 'You keep 100%.',
                        icon: Icons.account_balance_wallet_outlined,
                        green: true),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Send Offer', loading: _busy, onTap: () => _send(selectedJob)),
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
