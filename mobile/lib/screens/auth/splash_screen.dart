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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 26),
              child: Column(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 86,
                          height: 86,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .14),
                            border: Border.all(color: Colors.white.withValues(alpha: .25)),
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: const Icon(Icons.home_work_outlined, size: 42, color: Colors.white),
                        ),
                        const SizedBox(height: 18),
                        Text('ServLocal',
                            style: SL.sora(34, weight: FontWeight.w800, color: Colors.white, spacing: -.8)),
                        const SizedBox(height: 6),
                        Text('Local services. Zero commission.',
                            style: SL.manrope(15, color: Colors.white.withValues(alpha: .85))),
                        const SizedBox(height: 24),
                        const Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _GlassChip(icon: Icons.shield_outlined, label: 'Verified pros'),
                            _GlassChip(icon: Icons.account_balance_wallet_outlined, label: 'Cash direct'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _SplashButton(
                    label: 'Get Started',
                    filled: true,
                    onTap: () => Navigator.pushNamed(context, Routes.signIn),
                  ),
                  const SizedBox(height: 18),
                  Text('Join 5,000+ verified professionals',
                      style: SL.manrope(12.5, color: Colors.white.withValues(alpha: .8))),
                ],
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
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(label, style: SL.manrope(12, weight: FontWeight.w700, color: Colors.white)),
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
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: filled ? 16 : 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? Colors.white : Colors.white.withValues(alpha: .12),
          border: filled ? null : Border.all(color: Colors.white.withValues(alpha: .5), width: 1.4),
          borderRadius: BorderRadius.circular(15),
          boxShadow: filled
              ? [const BoxShadow(color: Color(0x6600282E), blurRadius: 24, offset: Offset(0, 10), spreadRadius: -8)]
              : null,
        ),
        child: Text(label, style: SL.sora(15.5, color: filled ? SL.tealDeep : Colors.white)),
      ),
    );
  }
}
