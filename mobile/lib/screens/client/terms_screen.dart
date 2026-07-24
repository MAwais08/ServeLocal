import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings → Terms & policies. Real static content.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const _sections = [
    (
      'The zero-commission model',
      'ServLocal never takes a cut of what you pay a pro. Clients book and pay pros directly, '
          'in cash. Pros keep 100% of every job and instead pay a flat \$5/month subscription '
          'for listing and booking tools.',
    ),
    (
      'Booking requests',
      'A booking request is not confirmed until the pro accepts it, or you accept a time the '
          'pro proposes. Either side can decline a request or cancel a confirmed booking; '
          'please give reasonable notice.',
    ),
    (
      'Reviews',
      'Reviews must reflect a genuine completed job. We may remove reviews that are abusive, '
          'off-topic, or clearly fake.',
    ),
    (
      'Pro verification',
      'A "Verified" badge means a pro has submitted a government ID and proof of insurance for '
          'review. It is not a guarantee of workmanship — always confirm scope and price before '
          'work begins.',
    ),
    (
      'Account suspension',
      'We may suspend accounts that violate these terms, including fraudulent bookings, '
          'harassment, or repeated no-shows.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Terms & policies', subtitle: 'Last updated July 2026'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  Text(
                    'These terms are illustrative content for this demo app, not a binding '
                    'legal agreement.',
                    style: SL.manrope(12.5, color: SL.muted, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  for (final (title, body) in _sections) ...[
                    Text(title, style: SL.sora(15)),
                    const SizedBox(height: 6),
                    Text(body, style: SL.manrope(13, color: SL.body, height: 1.6)),
                    const SizedBox(height: 18),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
