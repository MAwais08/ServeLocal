import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// J — Forgot Password. Sends a (mock) reset link and reveals the confirmation
/// card only once a valid email has been submitted.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await AuthService().sendPasswordReset(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sent = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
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
            const SLHeader(title: 'Reset password'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: const [
                              BoxShadow(color: Color(0x2E082C34), blurRadius: 18, offset: Offset(0, 6), spreadRadius: -8),
                            ],
                          ),
                          child: const Icon(Icons.lock_outline_rounded, size: 34, color: SL.teal),
                        ),
                        const SizedBox(height: 16),
                        Text('Forgot your password?', style: SL.sora(20, spacing: -.4)),
                        const SizedBox(height: 5),
                        Text(
                          "Enter your email and we'll send a\nsecure reset link",
                          textAlign: TextAlign.center,
                          style: SL.manrope(13.5, color: SL.muted, height: 1.55),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    const SLFieldLabel('Email address'),
                    SLTextField(
                      controller: _email,
                      icon: Icons.mail_outline_rounded,
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.email,
                      onSubmitted: (_) => _send(),
                    ),
                    const SizedBox(height: 16),
                    SLPrimaryButton('Send Reset Link', loading: _busy, onTap: _send),
                    if (_sent) ...[
                      const SizedBox(height: 24),
                      SLCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: Color(0x1F22C55E),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check_rounded, size: 22, color: SL.green),
                            ),
                            const SizedBox(height: 10),
                            Text('Check your inbox', style: SL.sora(14.5, color: SL.greenDark)),
                            const SizedBox(height: 5),
                            Text.rich(
                              TextSpan(children: [
                                const TextSpan(text: 'We sent a reset link to\n'),
                                TextSpan(
                                    text: _email.text.trim(),
                                    style: SL.manrope(13, weight: FontWeight.w800, color: SL.body)),
                              ]),
                              textAlign: TextAlign.center,
                              style: SL.manrope(13, color: SL.body, height: 1.5),
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: _send,
                              child: Text.rich(
                                TextSpan(children: [
                                  const TextSpan(text: "Didn't get it? "),
                                  TextSpan(
                                      text: 'Resend',
                                      style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal)),
                                ]),
                                style: SL.manrope(12.5, color: SL.hint),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Center(
                      child: GestureDetector(
                        onTap: () => Navigator.maybePop(context),
                        child: Text('← Back to Sign In',
                            style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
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
