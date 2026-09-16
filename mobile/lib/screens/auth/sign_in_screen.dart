import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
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
  SessionState? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cache the reference here (safe) rather than looking it up inside
    // dispose() (unsafe — the widget tree may already be mid-teardown by then,
    // e.g. when a test swaps out the whole tree, throwing "Looking up a
    // deactivated widget's ancestor is unsafe").
    _session = context.read<SessionState>();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    // Otherwise a failed attempt's error banner can resurface on a later visit
    // to this screen with no new sign-in attempt having been made.
    _session?.errorMessage = null;
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionState>();
    FocusScope.of(context).unfocus();
    try {
      await session.signIn(_email.text.trim(), _password.text);
    } catch (_) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !session.isSignedIn) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      session.isPro ? Routes.workerDashboard : Routes.home,
      (route) => false,
    );
  }

  Future<void> _socialSignIn(String provider) async {
    final session = context.read<SessionState>();
    final signup = context.read<SignupController>();
    try {
      await session.signInWithSocial(provider);
    } catch (_) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !session.isSignedIn) return;

    if (session.user?.phone.trim().isEmpty ?? true) {
      signup.isCompletingSocialProfile = true;
      Navigator.pushNamed(context, Routes.confirmPhone);
      return;
    }

    if (session.isPro && (session.user?.verificationStatus == null || session.user?.verificationStatus == 'UNSUBMITTED')) {
      signup.isCompletingSocialProfile = true;
      Navigator.pushNamed(context, Routes.workerRegistration, arguments: {'step': 3});
      return;
    }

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
        backgroundColor: SL.bg,
        body: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: SL.inkHeaderGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
                child: CustomPaint(
                  painter: const SLDottedTexturePainter(),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SLBackButton(),
                        const SizedBox(height: 14),
                        Text('Welcome back', style: SL.sora(24, color: Colors.white, spacing: -.5)),
                        const SizedBox(height: 4),
                        Text(
                          isPro ? 'Sign in to manage your jobs & earnings' : 'Sign in to book local pros',
                          style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .85)),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: .2)),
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
                ),
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                  children: [
                    if (session.errorMessage != null) ...[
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
                                session.errorMessage!,
                                style: SL.manrope(13, weight: FontWeight.w600, color: const Color(0xFF991B1B)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Social Sign In Group
                    _SocialButton.google(
                        onTap: session.busy ? null : () => _socialSignIn('google')),
                    const SizedBox(height: 10),
                    _SocialButton.apple(
                        onTap: session.busy ? null : () => _socialSignIn('apple')),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('or continue with email',
                              style: SL.manrope(12, weight: FontWeight.w600, color: SL.hint)),
                        ),
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                      ],
                    ),
                    const SizedBox(height: 22),
                    // Form Card Container
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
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
                          const SLFieldLabel('Email'),
                          SLTextField(
                            controller: _email,
                            icon: Icons.mail_outline_rounded,
                            hint: 'you@example.com',
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: Validators.email,
                          ),
                          const SizedBox(height: 15),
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
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: GestureDetector(
                              onTap: () => Navigator.pushNamed(context, Routes.forgotPassword),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Text('Forgot password?',
                                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    SLPrimaryButton('Sign In', loading: session.busy, onTap: _submit),
                    const SizedBox(height: 18),
                    Center(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'New here? ', style: SL.manrope(13.5, color: SL.muted)),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x18000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: dark ? SL.navy : Colors.white,
          borderRadius: BorderRadius.circular(SL.rBtn),
          border: dark ? null : Border.all(color: SL.border),
          boxShadow: dark
              ? const [
                  BoxShadow(
                    color: Color(0x1A082C34),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ]
              : const [
                  BoxShadow(
                    color: Color(0x0A082C34),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (dark)
              const Icon(Icons.apple, size: 20, color: Colors.white)
            else
              Text('G', style: SL.sora(18, weight: FontWeight.w800, color: SL.google)),
            const SizedBox(width: 10),
            Text(label,
                style: SL.manrope(14, weight: FontWeight.w700, color: dark ? Colors.white : SL.ink)),
          ],
        ),
      ),
    );
  }
}
