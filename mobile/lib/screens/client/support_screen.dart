import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// T — Help & Support (interactive FAQ).
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  static const _issueTypes = ['No-show', 'Quality', 'Overcharge', 'Other'];
  static const _faqs = [
    (
      'How does cash payment work?',
      'Pay your worker directly in cash when the job is done. ServLocal never touches your money — 100% goes to them.'
    ),
    (
      "What if a worker doesn't show up?",
      'Report it from this screen — no-shows are penalised and you get priority rebooking with another verified pro.'
    ),
    (
      'Can I cancel a booking for free?',
      'Yes — cancellation is free up to 2 hours before the appointment start time.'
    ),
    (
      'Are workers background checked?',
      'Every pro uploads a government ID and proof of insurance before earning the Verified badge.'
    ),
  ];

  int _issueType = 0;
  int _openFaq = 0;
  final _desc = TextEditingController();

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  void _submitReport() {
    if (_desc.text.trim().isEmpty) {
      slSnack(context, 'Please describe what happened', icon: Icons.info_outline);
      return;
    }
    FocusScope.of(context).unfocus();
    _desc.clear();
    slSnack(context, 'Report sent — we\'ll reply within 2 hours');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Help & support'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  Row(
                    children: const [
                      _QuickCard(
                          icon: Icons.flag_outlined, color: SL.red, label: 'Report a Problem'),
                      SizedBox(width: 9),
                      _QuickCard(
                          icon: Icons.calendar_today_outlined,
                          color: SL.teal,
                          label: 'Booking Issue'),
                      SizedBox(width: 9),
                      _QuickCard(
                          icon: Icons.payments_outlined,
                          color: SL.green,
                          label: 'Payment Question'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SLCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Report a problem', style: SL.sora(14.5)),
                        const SizedBox(height: 2),
                        Text('This goes straight to our support team',
                            style: SL.manrope(12, color: SL.hint)),
                        const SizedBox(height: 13),
                        const SLFieldLabel('Select booking'),
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: SL.bgSubtle,
                            border: Border.all(color: SL.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Marcus Johnson · May 26',
                                    style: SL.manrope(13, weight: FontWeight.w700)),
                              ),
                              const Icon(Icons.keyboard_arrow_down_rounded,
                                  size: 18, color: SL.hint),
                            ],
                          ),
                        ),
                        const SizedBox(height: 13),
                        const SLFieldLabel('Issue type'),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (var i = 0; i < _issueTypes.length; i++)
                              GestureDetector(
                                onTap: () => setState(() => _issueType = i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 13, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: _issueType == i ? SL.navy : SL.bgSubtle,
                                    border: _issueType == i
                                        ? null
                                        : Border.all(color: SL.border),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(_issueTypes[i],
                                      style: SL.manrope(11.5,
                                          weight: _issueType == i
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                          color: _issueType == i
                                              ? Colors.white
                                              : SL.label)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        const SLFieldLabel('Description'),
                        SLTextField(
                            controller: _desc,
                            hint: 'Tell us what happened…',
                            maxLines: 3,
                            fill: SL.bgSubtle),
                        const SizedBox(height: 14),
                        GestureDetector(
                          onTap: _submitReport,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: SL.teal, borderRadius: BorderRadius.circular(12)),
                            child: Text('Submit Report', style: SL.sora(13.5, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Frequently asked', style: SL.sora(15.5)),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(SL.rCardLg),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < _faqs.length; i++)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                setState(() => _openFaq = _openFaq == i ? -1 : i),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                border: i == _faqs.length - 1
                                    ? null
                                    : const Border(
                                        bottom: BorderSide(color: SL.divider)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(_faqs[i].$1,
                                            style: SL.manrope(13.5,
                                                weight: FontWeight.w800)),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(_openFaq == i ? '−' : '+',
                                          style: SL.sora(15, color: SL.teal)),
                                    ],
                                  ),
                                  if (_openFaq == i) ...[
                                    const SizedBox(height: 8),
                                    Text(_faqs[i].$2,
                                        style: SL.manrope(12.5,
                                            color: SL.body, height: 1.55)),
                                  ],
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                    onTap: () async {
                      final uri = Uri.parse('mailto:support@servlocal.com');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      } else {
                        if (context.mounted) slSnack(context, 'Could not open email client', icon: Icons.error_outline);
                      }
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: SL.teal.withValues(alpha: .09),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child:
                              const Icon(Icons.mail_outline_rounded, size: 17, color: SL.teal),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('support@servlocal.com',
                                  style: SL.manrope(13.5, weight: FontWeight.w800)),
                              Text('Typically replies within 2 hours',
                                  style: SL.manrope(11.5, color: SL.muted)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 18, color: SL.faint),
                      ],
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

class _QuickCard extends StatelessWidget {
  const _QuickCard({required this.icon, required this.color, required this.label});
  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: SL.cardShadow,
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                style: SL.manrope(11.5, weight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
