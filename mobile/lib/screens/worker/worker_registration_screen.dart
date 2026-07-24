import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 08 — Worker Registration. Validated fields carry into the signup draft so
/// the "You're live" screen greets the new pro by name.
class WorkerRegistrationScreen extends StatefulWidget {
  const WorkerRegistrationScreen({super.key});

  @override
  State<WorkerRegistrationScreen> createState() => _WorkerRegistrationScreenState();
}

class _WorkerRegistrationScreenState extends State<WorkerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _trade = TextEditingController(text: 'Plumber');
  final _area = TextEditingController(text: 'SF · 10 mi');

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _trade.dispose();
    _area.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final draft = context.read<SignupController>().draft;
    draft.name = _name.text.trim();
    draft.email = _email.text.trim();
    // Sign the new pro in so the dashboard/profile greet them by name.
    context.read<SessionState>().adopt(draft.toUser(UserRole.pro));
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.workerPlan);
  }

  @override
  Widget build(BuildContext context) {
    final verification = context.watch<VerificationController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Become a pro', subtitle: 'Set up your worker account'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    const SLSectionLabel('Create your profile'),
                    const SizedBox(height: 10),
                    const SLFieldLabel('Full Name'),
                    SLTextField(
                      controller: _name,
                      hint: 'e.g. Marcus Johnson',
                      textCapitalization: TextCapitalization.words,
                      validator: Validators.name,
                    ),
                    const SizedBox(height: 12),
                    const SLFieldLabel('Email Address'),
                    SLTextField(
                      controller: _email,
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SLFieldLabel('Trade / Service'),
                              SLTextField(
                                controller: _trade,
                                hint: 'e.g. Plumber',
                                textCapitalization: TextCapitalization.words,
                                validator: (v) => Validators.required(v, 'Trade'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SLFieldLabel('Service Area'),
                              SLTextField(
                                controller: _area,
                                hint: 'City · radius',
                                validator: (v) => Validators.required(v, 'Service area'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const SLSectionLabel('ID & insurance verification'),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Upload a government ID and proof of insurance to earn your '),
                        TextSpan(
                            text: 'Verified badge',
                            style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                        const TextSpan(text: '.'),
                      ]),
                      style: SL.manrope(12.5, color: SL.muted, height: 1.5),
                    ),
                    const SizedBox(height: 10),
                    SLUploadCard(
                      icon: Icons.upload_rounded,
                      title: 'Government-issued ID',
                      sub: "Driver's license, passport, or state ID",
                      done: verification.idDoc != null,
                      onTap: () async {
                        final bytes = await pickImageBytes(context);
                        if (bytes != null && context.mounted) {
                          context.read<VerificationController>().setIdDoc(bytes);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    SLUploadCard(
                      icon: Icons.shield_outlined,
                      title: 'Proof of Insurance',
                      sub: 'Certificate of Liability Insurance',
                      done: verification.insuranceDoc != null,
                      onTap: () async {
                        final bytes = await pickImageBytes(context);
                        if (bytes != null && context.mounted) {
                          context.read<VerificationController>().setInsuranceDoc(bytes);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const SLBanner('Then just \$5/mo — cancel anytime, no commission ever.',
                        bold: 'First month free.', icon: Icons.card_giftcard_rounded),
                    const SizedBox(height: 16),
                    SLPrimaryButton('Continue → Choose Plan', onTap: _continue),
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
