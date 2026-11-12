import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// Y — Worker · Profile Tab.
class WorkerProfileScreen extends StatefulWidget {
  const WorkerProfileScreen({super.key});

  @override
  State<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends State<WorkerProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VerificationController>().loadFromServer();
      context.read<PaymentController>().load();
      final id = context.read<SessionState>().user?.id;
      if (id != null && id.isNotEmpty) context.read<ReviewController>().load(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final sessionState = context.watch<SessionState>();
    final user = sessionState.user;
    final avatarBytes = draft.avatarBytes ?? sessionState.avatarBytes;
    final avatarUrl = user?.avatarUrl;

    final name = user?.name ?? (draft.name.trim().isEmpty ? 'Pro' : draft.name.trim());
    final initials = user?.initials ?? 'P';
    final headline = user?.trade ?? '';
    final verification = context.watch<VerificationController>().status;
    final (verifyBadge, verifyColor) = switch (verification) {
      VerificationStatus.notStarted => ('Not started', SL.hint),
      VerificationStatus.pending => ('Pending', SL.amber),
      VerificationStatus.verified => ('✓ Verified', SL.teal),
      VerificationStatus.rejected => ('Rejected', SL.red),
    };
    final subStatus = context.watch<PaymentController>().status;
    final (subBadge, subColor) = switch (subStatus) {
      SubscriptionStatus.inactive => ('Inactive', SL.hint),
      SubscriptionStatus.trialing => ('Trial', SL.teal),
      SubscriptionStatus.active => ('Active', SL.green),
      SubscriptionStatus.pastDue => ('Past due', SL.amber),
      SubscriptionStatus.canceled => ('Canceled', SL.red),
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(bottom: 110),
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.inkHeaderGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
                    child: CustomPaint(
                      painter: const SLDottedTexturePainter(),
                      child: Padding(
                        padding:
                            EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 20, 22, 26),
                        child: Column(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .2),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white.withValues(alpha: .4), width: 2),
                              ),
                              child: avatarBytes != null
                                  ? Image.memory(
                                      avatarBytes,
                                      width: 72,
                                      height: 72,
                                      fit: BoxFit.cover,
                                    )
                                  : (avatarUrl != null && avatarUrl.isNotEmpty)
                                      ? Image.network(
                                          avatarUrl,
                                          width: 72,
                                          height: 72,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Text(initials, style: SL.sora(22, color: Colors.white)),
                                        )
                                      : Text(initials, style: SL.sora(22, color: Colors.white)),
                            ),
                            const SizedBox(height: 10),
                            Text(name,
                                style: SL.sora(19, color: Colors.white, spacing: -.3)),
                            const SizedBox(height: 2),
                            Text(headline,
                                style:
                                    SL.manrope(12.5, color: Colors.white.withValues(alpha: .8))),
                            const SizedBox(height: 10),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.star_rounded, size: 12, color: SL.yellow),
                                  const SizedBox(width: 5),
                                  Builder(builder: (context) {
                                    final s = context.watch<ReviewController>().summary;
                                    return Text(
                                      s.total == 0
                                          ? 'New pro'
                                          : '${s.avgRating!.toStringAsFixed(1)} · ${s.total} reviews',
                                      style: SL.manrope(11.5,
                                          weight: FontWeight.w800, color: Colors.white),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                  child: Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: SL.cardShadow,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _row(context, Icons.person_outline_rounded,
                                'Edit Public Profile', null, Routes.editPublicProfile),
                            _row(context, Icons.construction_outlined,
                                'Services & Pricing', null, Routes.servicesPricing),
                            _row(context, Icons.calendar_today_outlined, 'My Calendar',
                                null, Routes.calendar),
                            _row(context, Icons.star_border_rounded, 'My Reviews',
                                null, Routes.reviews,
                                arguments: {'workerId': user?.id ?? ''}),
                            _row(context, Icons.credit_card_rounded, 'Subscription',
                                subBadge, Routes.subscription,
                                badgeColor: subColor),
                            _row(context, Icons.verified_user_outlined,
                                'Verification Status', verifyBadge, Routes.verification,
                                badgeColor: verifyColor),
                            _row(context, Icons.notifications_none_rounded,
                                'Notifications', null, Routes.notifications),
                            _row(context, Icons.settings_outlined, 'Settings', null,
                                Routes.settings),
                            _row(context, Icons.support_agent_rounded, 'Support', null,
                                Routes.support,
                                divider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      GestureDetector(
                        onTap: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
                              title: Text('Log out of ServLocal Pro?', style: SL.sora(16, weight: FontWeight.w800)),
                              content: Text('You will need to sign back in to view your jobs and incoming requests.',
                                  style: SL.manrope(13, color: SL.body, height: 1.5)),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text('Cancel', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text('Log out', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true || !context.mounted) return;
                          context.read<BookingController>().clear();
                          await context.read<SessionState>().signOut();
                          if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, Routes.splash, (route) => false);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                          child: Text('Log out',
                              style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.red)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.profile),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String? badge,
      String? route,
      {Color badgeColor = SL.hint, bool divider = true, Map<String, dynamic>? arguments}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: route == null
          ? () => slSnack(context, '$label — coming soon')
          : () => Navigator.pushNamed(context, route, arguments: arguments),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: SL.teal),
            ),
            const SizedBox(width: 13),
            Expanded(child: Text(label, style: SL.manrope(13.5, weight: FontWeight.w700))),
            if (badge != null)
              Text(badge,
                  style: SL.manrope(12, weight: FontWeight.w700, color: badgeColor)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 17, color: SL.faint),
          ],
        ),
      ),
    );
  }
}

