import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Role Picker — the single entry point into Create Account. Asks "hire or
/// work?" first, then routes to the client form or worker registration.
/// Stores the choice on [SignupController.role], the one source of truth for
/// client-vs-pro during signup (never [SessionState]'s post-auth role).
class RolePickerScreen extends StatefulWidget {
  const RolePickerScreen({super.key});

  @override
  State<RolePickerScreen> createState() => _RolePickerScreenState();
}

class _RolePickerScreenState extends State<RolePickerScreen> {
  UserRole? _selected;
  bool _busy = false;
  NeedsProfileException? _pendingGoogle;
  bool _argsRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsRead) return;
    _argsRead = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is NeedsProfileException) {
      _pendingGoogle = args;
    }
  }

  void _afterSignedIn(SessionState session) {
    final user = session.user;
    // A brand-new Google account has no phone yet — verify it before moving on.
    if (user?.phone.trim().isEmpty ?? true) {
      context.read<SignupController>().isCompletingSocialProfile = true;
      Navigator.pushNamed(context, Routes.confirmPhone);
      return;
    }
    if (session.isPro && (user?.verificationStatus == null || user?.verificationStatus == 'UNSUBMITTED')) {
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

  Future<void> _continue() async {
    if (_selected == null) return;
    final signup = context.read<SignupController>();
    signup.role = _selected;

    // A Google sign-up already told the backend "no account, no role" once —
    // finish it with the same cached token instead of pushing to a password
    // form or prompting the native Google picker a second time.
    if (_pendingGoogle != null) {
      final session = context.read<SessionState>();
      setState(() => _busy = true);
      try {
        await session.completeProfile(role: _selected!);
        if (!mounted) return;
        _afterSignedIn(session);
      } on ApiException catch (e) {
        if (!mounted) return;
        slSnack(context, e.message, icon: Icons.error_outline);
      } catch (e) {
        if (!mounted) return;
        slSnack(context, e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''), icon: Icons.error_outline);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    FocusScope.of(context).unfocus();
    Navigator.pushNamed(
      context,
      _selected == UserRole.pro ? Routes.workerRegistration : Routes.clientSignup,
    );
  }

  Future<void> _continueWithGoogle() async {
    if (_selected == null) return;
    final session = context.read<SessionState>();
    final signup = context.read<SignupController>();
    signup.role = _selected;
    setState(() => _busy = true);
    try {
      await session.signInWithSocial('google', role: _selected);
      if (!mounted) return;
      _afterSignedIn(session);
    } on ApiException catch (e) {
      if (!mounted) return;
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''), icon: Icons.error_outline);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
              title: 'Get started',
              subtitle: _pendingGoogle != null
                  ? 'Continue as ${_pendingGoogle!.email} — are you here to hire, or to work?'
                  : 'Are you here to hire, or to work?',
              radius: 28,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                children: [
                  _RoleCard(
                    icon: Icons.handyman_outlined,
                    title: 'I need a service',
                    subtitle: 'Book trusted local pros and pay cash on completion',
                    selected: _selected == UserRole.client,
                    onTap: () => setState(() => _selected = UserRole.client),
                  ),
                  const SizedBox(height: 14),
                  _RoleCard(
                    icon: Icons.engineering_outlined,
                    title: 'I offer services',
                    subtitle: 'List your trade, get booked, get paid in cash — zero commission',
                    selected: _selected == UserRole.pro,
                    onTap: () => setState(() => _selected = UserRole.pro),
                  ),
                  const SizedBox(height: 26),
                  SLPrimaryButton(
                    _pendingGoogle != null ? 'Finish with Google' : 'Continue',
                    loading: _busy,
                    onTap: _selected == null ? null : _continue,
                  ),
                  if (_pendingGoogle == null) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('or', style: SL.manrope(12, weight: FontWeight.w600, color: SL.hint)),
                        ),
                        const Expanded(child: Divider(color: SL.dividerDark, height: 1)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _GoogleButton(
                      enabled: _selected != null,
                      loading: _busy,
                      onTap: _continueWithGoogle,
                    ),
                  ],
                  const SizedBox(height: 18),
                  Center(
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: 'Already have an account? ', style: SL.manrope(13.5, color: SL.muted)),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: GestureDetector(
                            onTap: () => Navigator.canPop(context)
                                ? Navigator.pop(context)
                                : Navigator.pushReplacementNamed(context, Routes.signIn),
                            child: Text('Sign in', style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? SL.teal.withValues(alpha: .06) : Colors.white,
          borderRadius: BorderRadius.circular(SL.rCardLg),
          border: Border.all(color: selected ? SL.teal : SL.border, width: selected ? 1.6 : 1),
          boxShadow: const [
            BoxShadow(color: Color(0x0C082C34), blurRadius: 16, offset: Offset(0, 4), spreadRadius: -2),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: selected ? SL.teal : SL.tealMint.withValues(alpha: .5),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 26, color: selected ? Colors.white : SL.tealDeep),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SL.sora(15.5, spacing: -.2)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: SL.manrope(12.5, color: SL.muted, height: 1.35)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? SL.teal : Colors.transparent,
                border: Border.all(color: selected ? SL.teal : SL.border, width: 1.6),
              ),
              child: selected ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.enabled, required this.loading, required this.onTap});
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading
          ? null
          : (enabled
              ? onTap
              : () => slSnack(context, 'Please select whether you need a service or offer services first',
                  icon: Icons.info_outline)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : SL.bgSubtle,
          borderRadius: BorderRadius.circular(SL.rBtn),
          border: Border.all(color: SL.border),
          boxShadow: enabled
              ? const [BoxShadow(color: Color(0x0A082C34), blurRadius: 8, offset: Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: SL.teal),
              )
            else ...[
              Text('G', style: SL.sora(18, weight: FontWeight.w800, color: enabled ? SL.google : SL.hint)),
              const SizedBox(width: 10),
              Text(
                'Continue with Google',
                style: SL.manrope(14, weight: FontWeight.w700, color: enabled ? SL.ink : SL.hint),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
