import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 07 — For Workers · Landing (Policy-Compliant Clean Design).
class WorkerLandingScreen extends StatelessWidget {
  const WorkerLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            // 1. Scrollable Main Content (Hero, 2x2 Grid, Pricing Card)
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _hero(context),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Why pros choose ServLocal', style: SL.sora(16, weight: FontWeight.w800)),
                        const SizedBox(height: 12),

                        // 2x2 Feature Grid
                        Row(
                          children: const [
                            Expanded(
                              child: _FeatureTile(
                                icon: Icons.payments_outlined,
                                title: '0% Commission',
                                sub: 'Keep 100% of job pay',
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: _FeatureTile(
                                icon: Icons.flash_on_rounded,
                                title: 'Cash on spot',
                                sub: 'Zero payout delays',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: const [
                            Expanded(
                              child: _FeatureTile(
                                icon: Icons.groups_outlined,
                                title: 'Local Clients',
                                sub: 'Nearby homeowners',
                              ),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: _FeatureTile(
                                icon: Icons.verified_user_outlined,
                                title: 'ID Verification',
                                sub: 'Earn a verified badge',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Sleek Pricing & ROI Offer Card
                        const PlanCard(
                          badge: '1-MONTH FREE TRIAL',
                          features: [
                            'Unlimited job bookings',
                            'Verified worker profile badge',
                            'In-app messaging & scheduling',
                            'Priority support from ServLocal',
                          ],
                          extra: _ComparisonPill(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Sticky Bottom CTA Bar Pinned to Screen Bottom
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0E082C34),
                    blurRadius: 16,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SLPrimaryButton(
                      'Start My Free Month →',
                      onTap: () => Navigator.pushNamed(context, Routes.workerRegistration),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'No charge today · Cancel anytime',
                      style: SL.manrope(11.5, color: SL.hint, weight: FontWeight.w600),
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

  Widget _hero(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: SL.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Background decorative glow ring
          Positioned(
            right: -30,
            top: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: SL.teal.withValues(alpha: .2), width: 24),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 20, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Nav Row
                Row(
                  children: [
                    const SLBackButton(dark: false),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .22),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user_rounded, size: 13, color: SL.tealLight),
                          const SizedBox(width: 5),
                          Text(
                            'SERVELOCAL FOR PROS',
                            style: SL.manrope(11, weight: FontWeight.w800, color: SL.tealLight, spacing: .4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Hero Headline
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Keep 100% of your earnings.\n'),
                    TextSpan(
                      text: 'Zero commissions.',
                      style: SL.sora(25, weight: FontWeight.w800, color: SL.tealSoft, spacing: -.5),
                    ),
                  ]),
                  style: SL.sora(25, weight: FontWeight.w800, color: Colors.white, spacing: -.5, height: 1.22),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keep 100% of your earnings. Flat \$5 monthly subscription with zero commission.',
                  style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .8), height: 1.5),
                ),
                const SizedBox(height: 16),

                // Trust Chips Row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: const [
                      _HeroChip('⚡ Direct Cash'),
                      SizedBox(width: 8),
                      _HeroChip('🛡️ ID Verified'),
                      SizedBox(width: 8),
                      _HeroChip('💵 0% Commission'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: SL.manrope(11.5, weight: FontWeight.w700, color: Colors.white)),
    );
  }
}

class _ComparisonPill extends StatelessWidget {
  const _ComparisonPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: SL.bgSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.check_rounded, size: 15, color: SL.teal),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('ServLocal: \$5/mo flat',
                      style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 14, color: SL.divider),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                const Icon(Icons.check_rounded, size: 15, color: SL.green),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('0% Job Commission',
                      style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.sub,
  });

  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SL.teal.withValues(alpha: .12), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A082C34),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: SL.teal),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.ink)),
                const SizedBox(height: 1),
                Text(sub, style: SL.manrope(11, color: SL.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared $5/month plan card with floating badge (used in worker_plan_screen.dart).
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.badge, required this.features, this.showPro = false, this.extra});
  final String badge;
  final List<String> features;
  final bool showPro;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 11),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: SL.teal.withValues(alpha: .35), width: 1.6),
            boxShadow: SL.floatShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showPro)
                Row(
                  children: [
                    Expanded(child: Text('ServLocal Pro', style: SL.sora(15))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: SL.navy, borderRadius: BorderRadius.circular(99)),
                      child: Text('PRO',
                          style: SL.manrope(10, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ],
                ),
              if (showPro) const SizedBox(height: 8) else const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(r'$5', style: SL.sora(36, weight: FontWeight.w800, spacing: -1)),
                  const SizedBox(width: 5),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text('/ month',
                        style: SL.manrope(13, weight: FontWeight.w700, color: SL.hint)),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              if (showPro)
                Text(r'$0 today — cancel anytime',
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.green))
              else
                Text('Then cancel anytime, no lock-in', style: SL.manrope(12, color: SL.hint)),
              const SizedBox(height: 13),
              for (final f in features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.check_rounded, size: 15, color: SL.green),
                      const SizedBox(width: 9),
                      Text(f,
                          style:
                              SL.manrope(13, weight: FontWeight.w600, color: SL.label)),
                    ],
                  ),
                ),
              if (extra != null) ...[const SizedBox(height: 5), extra!],
            ],
          ),
        ),
        Positioned(
          top: 0,
          left: 18,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: SL.teal,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(badge,
                style: SL.manrope(10.5,
                    weight: FontWeight.w800, color: Colors.white, spacing: .4)),
          ),
        ),
      ],
    );
  }
}

