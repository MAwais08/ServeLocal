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
  SessionState? _session;
  bool _needsRoleChoice = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cache the reference here (safe) rather than looking it up inside
    // dispose() (unsafe — the widget tree may already be mid-teardown by then,
    // e.g. when a test swaps out the whole tree, throwing "Looking up a
    // deactivated widget's ancestor is unsafe").
    _session = context.read<SessionState>();
    // Sign-up passes the email the user already typed, so they do not retype it.
    final arg = ModalRoute.of(context)?.settings.arguments;
    if (arg is String && arg.isNotEmpty && _email.text.isEmpty) _email.text = arg;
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
    setState(() => _needsRoleChoice = false);
    try {
      await session.signIn(_email.text.trim().toLowerCase(), _password.text);
    } on NeedsRoleChoiceException {
      if (mounted) setState(() => _needsRoleChoice = true);
      return;
    } on NeedsProfileException catch (e) {
      // Signed in to Firebase, but the signup was interrupted before a profile
      // was created — finish it from the role picker.
      if (mounted) Navigator.pushNamed(context, Routes.createAccount, arguments: e);
      return;
    } catch (_) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !session.isSignedIn) return;
    _afterSignIn(session);
  }

  /// The chooser's resolve — only shown when the same email/password matches
  /// both a Client and a Worker row (a genuine cross-table duplicate).
  Future<void> _chooseRole(UserRole role) async {
    final session = context.read<SessionState>();
    try {
      await session.signIn(_email.text.trim().toLowerCase(), _password.text, role: role);
    } catch (_) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !session.isSignedIn) return;
    setState(() => _needsRoleChoice = false);
    _afterSignIn(session);
  }

  Future<void> _socialSignIn(String provider) async {
    final session = context.read<SessionState>();
    final signup = context.read<SignupController>();
    try {
      await session.signInWithSocial(provider);
    } on NeedsProfileException catch (e) {
      if (!mounted) return;
      // No profile exists for this Google email and we don't know the role
      // yet — the Firebase user stays signed in, so the role picker can finish
      // the profile without prompting Google's native chooser again.
      Navigator.pushNamed(context, Routes.createAccount, arguments: e);
      return;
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

    _afterSignIn(session);
  }

  void _afterSignIn(SessionState session) {
    if (session.isPro && (session.user?.verificationStatus == null || session.user?.verificationStatus == 'UNSUBMITTED')) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        Routes.workerRegistration,
        (route) => false,
        arguments: {'step': 3},
      );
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
                          'Sign in to continue',
                          style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .85)),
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
                    if (_needsRoleChoice) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: SL.teal.withValues(alpha: .06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: SL.teal.withValues(alpha: .25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'This email is used by both a client and a pro account.',
                              style: SL.manrope(13, weight: FontWeight.w700, color: SL.ink),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: SLOutlineButton(
                                    'Continue as client',
                                    onTap: session.busy ? null : () => _chooseRole(UserRole.client),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SLOutlineButton(
                                    'Continue as pro',
                                    onTap: session.busy ? null : () => _chooseRole(UserRole.pro),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Social Sign In Group
                    _SocialButton.google(
                        onTap: session.busy ? null : () => _socialSignIn('google')),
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
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pushNamed(context, Routes.forgotPassword),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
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
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pushNamed(context, Routes.createAccount),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                                child: Text('Create account',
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

/// Apple Sign-In is decided-but-not-implemented — this button is deliberately
/// the only social option (see CLAUDE.md's Non-Negotiable/decisions notes).
class _SocialButton extends StatelessWidget {
  const _SocialButton.google({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SL.rBtn),
          border: Border.all(color: SL.border),
          boxShadow: const [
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
            Text('G', style: SL.sora(18, weight: FontWeight.w800, color: SL.google)),
            const SizedBox(width: 10),
            Text('Continue with Google',
                style: SL.manrope(14, weight: FontWeight.w700, color: SL.ink)),
          ],
        ),
      ),
    );
  }
}
