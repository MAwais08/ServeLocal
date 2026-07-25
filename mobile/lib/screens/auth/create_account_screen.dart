import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// C — Create Account · Step 1. Validated fields flow into the shared signup
/// draft and carry through Verify Phone → Preferences.
class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _agree = true;
  String? _errorMessage;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agree) {
      slSnack(context, 'Please accept the Terms & Privacy Policy', icon: Icons.info_outline);
      return;
    }
    setState(() => _errorMessage = null);
    try {
      final draft = context.read<SignupController>().draft;
      draft.name = _name.text.trim();
      draft.email = _email.text.trim();
      draft.phone = _phone.text.trim();
      draft.password = _password.text;
      FocusScope.of(context).unfocus();
      Navigator.pushNamed(context, Routes.verifyPhone);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
      slSnack(context, e.toString(), icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Create your account',
              bottom: Row(
                children: [
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 8),
                  const Expanded(child: _ProgressSegment(filled: false)),
                  const SizedBox(width: 8),
                  Text('Step 1 of 2',
                      style: SL.manrope(11.5,
                          weight: FontWeight.w700, color: Colors.white.withValues(alpha: .85))),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: SL.manrope(13, weight: FontWeight.w600, color: const Color(0xFF991B1B)),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const SLFieldLabel('Full Name'),
                    SLTextField(
                      controller: _name,
                      hint: 'e.g. Jenna Torres',
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: Validators.name,
                    ),
                    const SizedBox(height: 13),
                    const SLFieldLabel('Email'),
                    SLTextField(
                      controller: _email,
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 13),
                    const SLFieldLabel('Phone Number'),
                    SLTextField(
                      controller: _phone,
                      hint: '(415) 555-0123',
                      prefixText: '+1   ',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: Validators.phone,
                    ),
                    const SizedBox(height: 13),
                    const SLFieldLabel('Password'),
                    SLTextField(
                      controller: _password,
                      icon: Icons.lock_outline_rounded,
                      hint: 'Create a password',
                      obscure: true,
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: () => setState(() => _agree = !_agree),
                      behavior: HitTestBehavior.opaque,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SLCheckbox(checked: _agree),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                const TextSpan(text: 'I agree to the '),
                                TextSpan(
                                    text: 'Terms',
                                    style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal)),
                                const TextSpan(text: ' & '),
                                TextSpan(
                                    text: 'Privacy Policy',
                                    style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal)),
                              ]),
                              style: SL.manrope(13, color: SL.body, height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SLPrimaryButton('Continue', onTap: _continue),
                    const SizedBox(height: 16),
                    Center(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: 'Already have an account? ',
                              style: SL.manrope(13.5, color: SL.muted)),
                          WidgetSpan(
                            child: GestureDetector(
                              onTap: () => Navigator.maybePop(context),
                              child: Text('Sign in',
                                  style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
                            ),
                          ),
                        ]),
                      ),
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
        color: filled ? Colors.white : Colors.white.withValues(alpha: .25),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}
