import 'dart:async';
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
    final sessionState = context.watch<SessionState>();
    final avatarBytes = draft.avatarBytes ?? sessionState.avatarBytes;
    final avatarUrl = sessionState.user?.avatarUrl;

    final name = sessionState.user?.name ?? (draft.name.trim().isEmpty ? 'Pro' : draft.name.trim());
    final user = AppUser(name: name, email: draft.email);
    final firstName = user.firstName;
    final handle = name.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), '').split(RegExp(r'\s+'));
    final slug = handle.isEmpty ? 'pro' : '${handle.first}-${handle.length > 1 ? handle.last[0] : ''}';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            // Top Hero Header Container
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [SL.tealDark, Color(0xFF003840)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
                  child: Column(
                    children: [
                      // Avatar circle with verified badge
                      Stack(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            alignment: Alignment.center,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withValues(alpha: .5), width: 3.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x4400282E),
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: avatarBytes != null
                                ? Image.memory(
                                    avatarBytes,
                                    width: 84,
                                    height: 84,
                                    fit: BoxFit.cover,
                                  )
                                : (avatarUrl != null && avatarUrl.isNotEmpty)
                                    ? Image.network(
                                        avatarUrl,
                                        width: 84,
                                        height: 84,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Text(
                                          user.initials,
                                          style: SL.sora(28, weight: FontWeight.w800, color: SL.teal),
                                        ),
                                      )
                                    : Text(
                                        user.initials,
                                        style: SL.sora(28, weight: FontWeight.w800, color: SL.teal),
                                      ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: SL.green,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Application submitted!",
                        style: SL.sora(24, weight: FontWeight.w800, color: Colors.white, spacing: -.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Welcome to ServLocal, $firstName',
                        style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .88)),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bolt_rounded, size: 14, color: Color(0xFFFFD54F)),
                            const SizedBox(width: 5),
                            Text(
                              'Under review · 30-day trial active',
                              style: SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Scrollable Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  // Mini Stat Badges Row
                  Row(
                    children: const [
                      _MiniStat('Under review', 'ID check in progress', icon: Icons.hourglass_top_rounded),
                      SizedBox(width: 8),
                      _MiniStat('Searchable', 'in your area', icon: Icons.travel_explore_rounded),
                      SizedBox(width: 8),
                      _MiniStat('1 mo. FREE', 'trial active', color: SL.green, icon: Icons.stars_rounded),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // What Happens Next
                  Text('What happens next', style: SL.sora(15.5, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  const _StepRow(
                    1,
                    'Clients find your profile',
                    'Once our team approves your ID, your listing appears in local search',
                    Icons.search_rounded,
                  ),
                  const SizedBox(height: 10),
                  const _StepRow(
                    2,
                    'You get direct job requests',
                    'Accept or decline — you stay in 100% control',
                    Icons.notifications_active_rounded,
                  ),
                  const SizedBox(height: 10),
                  const _StepRow(
                    3,
                    'Do the job, get paid in cash',
                    'Direct cash payments — 0% platform commission',
                    Icons.payments_rounded,
                  ),
                  const SizedBox(height: 14),

                  // Copy Profile Link Card
                  _CopyLinkCard(slug: slug),
                ],
              ),
            ),

            // Sticky Bottom CTA Bar
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: SL.border)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0C082C34),
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: SLPrimaryButton(
                  'Go to My Dashboard →',
                  onTap: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    Routes.workerDashboard,
                    (route) => false,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.title, this.sub, {this.color = SL.ink, required this.icon});
  final String title;
  final String sub;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SL.border.withValues(alpha: .6)),
          boxShadow: SL.cardShadowLg,
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 4),
            Text(title, style: SL.manrope(11.5, weight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(sub, style: SL.manrope(10, color: SL.hint)),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.n, this.title, this.sub, this.icon);
  final int n;
  final String title;
  final String sub;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .1),
              shape: BoxShape.circle,
            ),
            child: Text('$n', style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: SL.manrope(13, weight: FontWeight.w800)),
                const SizedBox(height: 1),
                Text(sub, style: SL.manrope(11.5, color: SL.muted)),
              ],
            ),
          ),
          Icon(icon, size: 18, color: SL.teal.withValues(alpha: .6)),
        ],
      ),
    );
  }
}

class _CopyLinkCard extends StatefulWidget {
  const _CopyLinkCard({required this.slug});
  final String slug;

  @override
  State<_CopyLinkCard> createState() => _CopyLinkCardState();
}

class _CopyLinkCardState extends State<_CopyLinkCard> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: 'servlocal.com/pro/${widget.slug}'));
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      onTap: _copy,
      child: Row(
        children: [
          const Icon(Icons.link_rounded, size: 16, color: SL.teal),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'servlocal.com/pro/${widget.slug}',
              style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _copied
                ? Text(
                    'Copied! ✓',
                    key: const ValueKey('copied'),
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.green),
                  )
                : Text(
                    'Copy',
                    key: const ValueKey('copy'),
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal),
                  ),
          ),
        ],
      ),
    );
  }
}
