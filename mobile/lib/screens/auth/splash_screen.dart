import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';

/// A — Splash / Welcome.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSession();
    });
  }

  Future<void> _checkSession() async {
    final session = context.read<SessionState>();
    final restored = await session.tryRestoreSession();
    if (!mounted) return;
    if (restored) {
      // A Google user who closed the app on the phone step has a profile but no number yet.
      if (session.user?.phone.trim().isEmpty ?? true) {
        context.read<SignupController>().isCompletingSocialProfile = true;
        Navigator.pushReplacementNamed(context, Routes.confirmPhone);
        return;
      }
      Navigator.pushReplacementNamed(
        context,
        session.isPro ? Routes.workerDashboard : Routes.home,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: SL.splashGradient),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 26),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical - 26,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Polished Glass Hero Logo Container
                            Container(
                              width: 92,
                              height: 92,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: .12),
                                border: Border.all(color: Colors.white.withValues(alpha: .25), width: 1.5),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .18),
                                  shape: BoxShape.circle,
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x35000000),
                                      blurRadius: 20,
                                      offset: Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.home_work_rounded, size: 44, color: Colors.white),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              'ServLocal',
                              style: SL.sora(36, weight: FontWeight.w800, color: Colors.white, spacing: -.8),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Local services. Zero commission.',
                              style: SL.manrope(15, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .9)),
                            ),
                            const SizedBox(height: 28),
                            // Glass Feature Badges
                            const Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _GlassChip(icon: Icons.shield_outlined, label: 'Verified pros'),
                                _GlassChip(icon: Icons.account_balance_wallet_outlined, label: 'Cash direct'),
                                _GlassChip(icon: Icons.verified_user_outlined, label: 'Zero fees'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _SplashButton(
                        label: 'Get Started',
                        filled: true,
                        onTap: () => Navigator.pushNamed(context, Routes.signIn),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Join verified local professionals',
                        style: SL.manrope(12.5, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .85)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .28), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(label, style: SL.manrope(12, weight: FontWeight.w800, color: Colors.white)),
        ],
      ),
    );
  }
}

class _SplashButton extends StatelessWidget {
  const _SplashButton({required this.label, required this.filled, required this.onTap});
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: filled ? 16 : 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? Colors.white : Colors.white.withValues(alpha: .12),
          border: filled ? null : Border.all(color: Colors.white.withValues(alpha: .5), width: 1.4),
          borderRadius: BorderRadius.circular(16),
          boxShadow: filled
              ? const [
                  BoxShadow(
                    color: Color(0x5000282E),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                    spreadRadius: -4,
                  ),
                ]
              : null,
        ),
        child: Text(label, style: SL.sora(16, weight: FontWeight.w800, color: filled ? SL.tealDeep : Colors.white)),
      ),
    );
  }
}
