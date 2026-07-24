import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings → Privacy & data. Real static policy content.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = [
    (
      'What we collect',
      'Your name, email, phone number, service address, and the messages, bookings and '
          'reviews you create while using ServLocal. If you sign up as a pro, we also collect '
          'the verification documents you upload.',
    ),
    (
      'How we use it',
      "To connect you with local pros or clients, process bookings, show you relevant "
          "services, and keep the marketplace safe (fraud prevention, dispute resolution). "
          "We never sell your personal data to advertisers.",
    ),
    (
      'Sharing',
      'Your name, photo and rough location are visible to the other party once a booking is '
          'requested. Your exact address is only shared after a pro confirms a job.',
    ),
    (
      'Your choices',
      'You can edit or delete your profile at any time from Settings → Account & privacy, '
          'export your data on request, and opt out of promotional notifications from the '
          'Notifications toggle.',
    ),
    (
      'Data retention',
      'We keep booking and review history for as long as your account is active, and for a '
          'limited period afterwards for legal and safety records, then delete it.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Privacy & data', subtitle: 'Last updated July 2026'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  Text(
                    'This is a plain-language summary of how ServLocal handles your data. '
                    'It is illustrative content for this demo app, not a binding legal document.',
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
