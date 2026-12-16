import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/country_code.dart';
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
  bool _agree = false;
  bool _busy = false;
  bool _termsError = false;
  String? _errorMessage;
  final _scroll = ScrollController();
  CountryCode _country = CountryCode.us;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate()) return;
    context.read<SignupController>().isCompletingSocialProfile = false;
    if (!_agree) {
      setState(() => _termsError = true);
      slSnack(context, 'Please accept the Terms & Privacy Policy', icon: Icons.error_outline);
      return;
    }
    setState(() {
      _errorMessage = null;
      _busy = true;
    });
    try {
      final signup = context.read<SignupController>();
      signup.role = UserRole.client;
      final fullPhone = '${_country.dialCode}${_phone.text.trim().replaceAll(RegExp(r'\D'), '')}';
      await AuthService().checkAvailability(
        email: _email.text.trim().toLowerCase(),
        phone: fullPhone,
        role: UserRole.client,
      );
      if (!mounted) return;
      setState(() => _busy = false);

      final draft = signup.draft;
      draft.name = _name.text.trim();
      draft.email = _email.text.trim().toLowerCase();
      draft.phone = fullPhone;
      draft.password = _password.text;
      FocusScope.of(context).unfocus();
      Navigator.pushNamed(context, Routes.verifyPhone);
    } on ApiException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''));
    }
  }

  /// Shows the banner and scrolls to it: it sits above the form and was off-screen after Continue.
  void _showError(String message) {
    setState(() {
      _errorMessage = message;
      _busy = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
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
              title: 'Create your account',
              subtitle: 'Join ServLocal to book or offer services',
              radius: 28,
              bottom: Row(
                children: [
                  const Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 8),
                  const Expanded(child: _ProgressSegment(filled: false)),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Step 1 of 2',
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
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFF991B1B)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: SL.manrope(13, weight: FontWeight.w600, color: const Color(0xFF991B1B)),
                              ),
                            ),
                            if (_errorMessage!.toLowerCase().contains('already exists'))
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => Navigator.pushNamedAndRemoveUntil(
                                    context, Routes.signIn, (r) => r.isFirst,
                                    arguments: _email.text.trim()),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  child: Text('Sign in',
                                      style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0C082C34),
                            blurRadius: 16,
                            offset: Offset(0, 4),
                            spreadRadius: -2,
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SLFieldLabel('Full Name'),
                          SLTextField(
                            controller: _name,
                            icon: Icons.person_outline_rounded,
                            hint: 'Full name',
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            validator: Validators.name,
                          ),
                          const SizedBox(height: 15),
                          const SLFieldLabel('Email Address'),
                          SLTextField(
                            controller: _email,
                            icon: Icons.email_outlined,
                            hint: 'you@example.com',
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: Validators.email,
                          ),
                          const SizedBox(height: 15),
                          const SLFieldLabel('Phone Number'),
                          SLTextField(
                            controller: _phone,
                            prefix: CountryCodeChip(
                              country: _country,
                              onTap: () async {
                                  final picked = await pickCountryCode(context, _country);
                                  if (picked != null) setState(() => _country = picked);
                                },
                            ),
                            hint: '5551234567',
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            validator: (v) => Validators.phoneForCountry(v, _country),
                          ),
                          const SizedBox(height: 15),
                          const SLFieldLabel('Password'),
                          SLTextField(
                            controller: _password,
                            icon: Icons.lock_outline_rounded,
                            hint: 'Create a strong password',
                            obscure: true,
                            validator: Validators.password,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _termsError && !_agree ? SL.red : SL.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          GestureDetector(
                            onTap: () => setState(() => _agree = !_agree),
                            child: SLCheckbox(checked: _agree),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: 'I agree to the ',
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => setState(() => _agree = !_agree),
                                ),
                                TextSpan(
                                  text: 'Terms of Service',
                                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => Navigator.pushNamed(context, Routes.termsPolicies),
                                ),
                                TextSpan(
                                  text: ' & ',
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => setState(() => _agree = !_agree),
                                ),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () => Navigator.pushNamed(context, Routes.privacyPolicy),
                                ),
                              ]),
                              style: SL.manrope(12.5, color: SL.body, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    SLPrimaryButton('Continue', loading: _busy, onTap: _busy ? null : _continue),
                    const SizedBox(height: 18),
                    Center(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: 'Already have an account? ',
                              style: SL.manrope(13.5, color: SL.muted)),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pushNamedAndRemoveUntil(
                                  context, Routes.signIn, (r) => r.isFirst,
                                    arguments: _email.text.trim()),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                                child: Text('Sign in',
                                    style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
                              ),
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 5,
      decoration: BoxDecoration(
        color: filled ? Colors.white : Colors.white.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(99),
        boxShadow: filled
            ? const [
                BoxShadow(color: Color(0x30FFFFFF), blurRadius: 4, offset: Offset(0, 1)),
              ]
            : null,
      ),
    );
  }
}
