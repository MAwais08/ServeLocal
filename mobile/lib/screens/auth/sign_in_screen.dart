import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// B — Sign In. A role switch ("I need help" = client, "I'm a pro" = worker)
/// drives the subtitle, the Sign In destination, and the "New here?" link.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionState>();
    FocusScope.of(context).unfocus();
    try {
      await session.signIn(_email.text.trim(), _password.text);
    } on ApiException catch (_) {
      setState(() {});
      return;
    }
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      session.isPro ? Routes.workerDashboard : Routes.home,
      (route) => false,
    );
  }

  Future<void> _socialSignIn(String provider) async {
    final session = context.read<SessionState>();
    await session.signInWithSocial(provider);
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      session.isPro ? Routes.workerDashboard : Routes.home,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final isPro = session.isPro;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: SL.headerGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
              ),
              padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SLBackButton(),
                  const SizedBox(height: 16),
                  Text('Welcome back', style: SL.sora(24, color: Colors.white, spacing: -.5)),
                  const SizedBox(height: 4),
                  Text(
                    isPro ? 'Sign in to manage your jobs & earnings' : 'Sign in to book local pros',
                    style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .8)),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        _roleTab('I need help',
                            active: !isPro,
                            onTap: () => session.setRole(UserRole.client)),
                        _roleTab("I'm a pro",
                            active: isPro, onTap: () => session.setRole(UserRole.pro)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                  children: [
                    if (session.errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          session.errorMessage!,
                          style: SL.manrope(13, weight: FontWeight.w600, color: const Color(0xFF991B1B)),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _SocialButton.google(
                        onTap: session.busy ? null : () => _socialSignIn('google')),
                    const SizedBox(height: 10),
                    _SocialButton.apple(
                        onTap: session.busy ? null : () => _socialSignIn('apple')),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text('or continue with email', style: SL.manrope(12, color: SL.hint)),
                        ),
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const SLFieldLabel('Email'),
                    SLTextField(
                      controller: _email,
                      icon: Icons.mail_outline_rounded,
                      hint: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Password'),
                    SLTextField(
                      controller: _password,
                      icon: Icons.lock_outline_rounded,
                      hint: 'Your password',
                      obscure: true,
                      textInputAction: TextInputAction.done,
                      validator: Validators.password,
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        onTap: () => Navigator.pushNamed(context, Routes.forgotPassword),
                        child: Text('Forgot password?',
                            style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SLPrimaryButton('Sign In', loading: session.busy, onTap: _submit),
                    const SizedBox(height: 18),
                    Center(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'New here? ', style: SL.manrope(13.5, color: SL.muted)),
                          WidgetSpan(
                            child: GestureDetector(
                              onTap: () => Navigator.pushNamed(
                                  context, isPro ? Routes.workerLanding : Routes.createAccount),
                              child: Text(isPro ? 'Become a pro' : 'Create account',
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

  Widget _roleTab(String label, {required bool active, required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(label,
              style: SL.manrope(12.5,
                  weight: FontWeight.w800, color: active ? SL.tealDeep : Colors.white)),
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton.google({this.onTap})
      : dark = false,
        label = 'Continue with Google';
  const _SocialButton.apple({this.onTap})
      : dark = true,
        label = 'Continue with Apple';

  final bool dark;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: dark ? SL.navy : Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: dark
              ? null
              : [const BoxShadow(color: Color(0x1F082C34), blurRadius: 10, offset: Offset(0, 3), spreadRadius: -4)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (dark)
              const Icon(Icons.apple, size: 18, color: Colors.white)
            else
              Text('G', style: SL.sora(17, weight: FontWeight.w800, color: SL.google)),
            const SizedBox(width: 10),
            Text(label,
                style: SL.manrope(14, weight: FontWeight.w700, color: dark ? Colors.white : SL.ink)),
          ],
        ),
      ),
    );
  }
}
