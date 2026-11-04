import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';

/// Worker Profile → Verification Status. Upload ID + proof of insurance,
/// submit for review — status flows Not started → Pending → Verified, or
/// Rejected (an admin's call; a rejected worker can re-upload). Shares state
/// with Worker Registration's upload cards.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VerificationController>().loadFromServer();
      context.read<NotificationController>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = context.watch<VerificationController>();
    // The admin's reason is only stored in the notification they send on rejection.
    String? rejectionReason;
    if (v.status == VerificationStatus.rejected) {
      for (final n in context.watch<NotificationController>().items) {
        if (n.type == 'verification_rejected') {
          rejectionReason = n.body;
          break;
        }
      }
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Verification', subtitle: 'ID & insurance review'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  _statusCard(v.status),
                  if (rejectionReason != null && rejectionReason.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SLBanner(rejectionReason, bold: 'Reason: ', icon: Icons.info_outline),
                  ],
                  const SizedBox(height: 18),
                  const SLSectionLabel('Documents'),
                  const SizedBox(height: 10),
                  SLUploadCard(
                    icon: Icons.upload_rounded,
                    title: 'Government-issued ID',
                    sub: "Driver's license, passport, or state ID",
                    done: v.idDoc != null,
                    onTap: (v.status == VerificationStatus.notStarted ||
                            v.status == VerificationStatus.rejected)
                        ? () async {
                            final bytes = await pickImageBytes(context);
                            if (bytes != null && context.mounted) v.setIdDoc(bytes);
                          }
                        : null,
                  ),
                  const SizedBox(height: 10),
                  SLUploadCard(
                    icon: Icons.shield_outlined,
                    title: 'Proof of Insurance',
                    sub: 'Certificate of Liability Insurance',
                    done: v.insuranceDoc != null,
                    onTap: (v.status == VerificationStatus.notStarted ||
                            v.status == VerificationStatus.rejected)
                        ? () async {
                            final bytes = await pickImageBytes(context);
                            if (bytes != null && context.mounted) v.setInsuranceDoc(bytes);
                          }
                        : null,
                  ),
                  const SizedBox(height: 18),
                  if (v.status == VerificationStatus.notStarted ||
                      v.status == VerificationStatus.rejected)
                    SLPrimaryButton(
                      'Submit for Review',
                      onTap: v.canSubmit
                          ? () async {
                              final ctrl = context.read<VerificationController>();
                              final ok = await ctrl.submit();
                              if (!context.mounted) return;
                              if (ok) {
                                slSnack(context,
                                    'Submitted — an admin will review your documents');
                              } else {
                                slSnack(
                                    context,
                                    ctrl.errorMessage ??
                                        'Upload failed. Check your connection and try again.',
                                    icon: Icons.error_outline);
                              }
                            }
                          : null,
                    )
                  else if (v.status == VerificationStatus.pending)
                    const SLBanner('Your documents are being reviewed…',
                        bold: 'Pending review', icon: Icons.hourglass_top_rounded)
                  else if (v.status == VerificationStatus.verified)
                    const SLBanner('Clients now see a Verified badge on your profile.',
                        bold: '✓ Verified', icon: Icons.verified_user_outlined, green: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusCard(VerificationStatus status) {
    final (label, color, icon) = switch (status) {
      VerificationStatus.notStarted => ('Not started', SL.hint, Icons.radio_button_unchecked),
      VerificationStatus.pending => ('Pending review', SL.amber, Icons.hourglass_top_rounded),
      VerificationStatus.verified => ('Verified', SL.green, Icons.verified_user_rounded),
      VerificationStatus.rejected => ('Rejected', SL.red, Icons.cancel_rounded),
    };
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color.withValues(alpha: .1), shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Verification status', style: SL.manrope(12, color: SL.hint)),
                Text(label, style: SL.sora(15, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
