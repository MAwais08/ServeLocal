import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// F — Worker · You're Live!
class WorkerLiveScreen extends StatelessWidget {
  const WorkerLiveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final name = draft.name.trim().isEmpty ? 'Marcus Johnson' : draft.name.trim();
    final user = AppUser(name: name, email: draft.email);
    final firstName = user.firstName;
    final handle = name.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), '').split(RegExp(r'\s+'));
    final slug = handle.isEmpty ? 'pro' : '${handle.first}-${handle.length > 1 ? handle.last[0] : ''}';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .38, .385, 1],
              colors: [SL.tealDark, SL.teal, SL.bg, SL.bg],
            ),
          ),
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
              children: [
                Column(
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: .4), width: 4),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x6600282E),
                              blurRadius: 30,
                              offset: Offset(0, 12),
                              spreadRadius: -10),
                        ],
                      ),
                      child: Text(user.initials,
                          style: SL.sora(28, weight: FontWeight.w800, color: SL.teal)),
                    ),
                    const SizedBox(height: 14),
                    Text("You're live!",
                        style: SL.sora(24,
                            weight: FontWeight.w800, color: Colors.white, spacing: -.5)),
                    const SizedBox(height: 4),
                    Text('Welcome to ServLocal, $firstName',
                        style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .85))),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Profile is live · Trial started',
                              style: SL.manrope(11.5,
                                  weight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: const [
                    _MiniStat('Verified', 'badge earned', color: SL.teal),
                    SizedBox(width: 9),
                    _MiniStat('Searchable', 'in your area'),
                    SizedBox(width: 9),
                    _MiniStat('1 mo. FREE', 'trial active', color: SL.green),
                  ],
                ),
                const SizedBox(height: 22),
                Text('What happens next', style: SL.sora(15.5)),
                const SizedBox(height: 10),
                const _StepRow(1, 'Clients find your profile',
                    'Your listing is live in search results right now'),
                const SizedBox(height: 10),
                const _StepRow(2, 'You get a booking request',
                    'Accept or decline — you stay in control'),
                const SizedBox(height: 10),
                const _StepRow(3, 'Do the job, get paid in cash',
                    '100% of what the client pays is yours'),
                const SizedBox(height: 14),
                SLCard(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: 'servlocal.com/pro/$slug'));
                    slSnack(context, 'Profile link copied', icon: Icons.link_rounded);
                  },
                  child: Row(
                    children: [
                      const Icon(Icons.link_rounded, size: 16, color: SL.teal),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('servlocal.com/pro/$slug',
                            style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label)),
                      ),
                      Text('Copy',
                          style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SLPrimaryButton('Go to My Dashboard →',
                    onTap: () => Navigator.pushNamedAndRemoveUntil(
                        context, Routes.workerDashboard, (route) => false)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.title, this.sub, {this.color = SL.ink});
  final String title;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: SL.cardShadowLg,
        ),
        child: Column(
          children: [
            Text(title, style: SL.manrope(12, weight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(sub, style: SL.manrope(10.5, color: SL.hint)),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.n, this.title, this.sub);
  final int n;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .1),
              shape: BoxShape.circle,
            ),
            child: Text('$n', style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: SL.manrope(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 1),
                Text(sub, style: SL.manrope(12, color: SL.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
