import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 07 — For Workers · Landing.
class WorkerLandingScreen extends StatelessWidget {
  const WorkerLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Why join ServLocal?', style: SL.sora(16)),
                  const SizedBox(height: 12),
                  const _WhyRow(Icons.payments_outlined, '0% commission, ever',
                      'Every dollar a client pays is yours'),
                  const SizedBox(height: 10),
                  const _WhyRow(Icons.trending_up_rounded, 'Get paid in cash, on the spot',
                      'No payout delays or holdbacks'),
                  const SizedBox(height: 10),
                  const _WhyRow(Icons.groups_outlined, 'Thousands of nearby homeowners',
                      'Steady local demand in your area'),
                  const SizedBox(height: 10),
                  const _WhyRow(Icons.bolt_outlined, 'Appear in top search instantly',
                      'Verified pros rank higher'),
                  const SizedBox(height: 24),
                  const PlanCard(
                    badge: '1-MONTH FREE TRIAL',
                    features: [
                      'Unlimited job bookings',
                      'Verified worker profile badge',
                      'In-app messaging & scheduling',
                      'Priority support from ServLocal',
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text('How we compare', style: SL.sora(16)),
                  const SizedBox(height: 10),
                  _compareTable(),
                  const SizedBox(height: 18),
                  SLPrimaryButton('Start My Free Month',
                      onTap: () => Navigator.pushNamed(context, Routes.workerRegistration)),
                ],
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
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -40,
            top: -40,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: SL.teal.withValues(alpha: .25), width: 26),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SLBackButton(),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: SL.teal.withValues(alpha: .25),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('JOIN 5,000+ LOCAL PROS',
                      style: SL.manrope(11,
                          weight: FontWeight.w800, color: SL.tealLight, spacing: .4)),
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Keep 100% of your earnings.\n'),
                    TextSpan(
                        text: 'No commissions.',
                        style: SL.sora(26,
                            weight: FontWeight.w800, color: SL.tealSoft, spacing: -.6)),
                  ]),
                  style: SL.sora(26,
                      weight: FontWeight.w800, color: Colors.white, spacing: -.6, height: 1.2),
                ),
                const SizedBox(height: 8),
                Text('Unlike other apps, we never take a cut. One flat monthly fee. That\'s it.',
                    style: SL.manrope(13.5,
                        color: Colors.white.withValues(alpha: .75), height: 1.55)),
                const SizedBox(height: 16),
                Row(
                  children: const [
                    _HeroChip('4.9★ rated'),
                    SizedBox(width: 8),
                    _HeroChip('BG checks'),
                    SizedBox(width: 8),
                    _HeroChip('Cash direct'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compareTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: SL.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: SL.bgSubtle,
            child: _tableRow('', 'ServLocal', 'Others',
                header: true, aColor: SL.teal, bColor: SL.label),
          ),
          _tableRow('Commission', '0%', '15–30%', aColor: SL.green, bColor: SL.redDark),
          _tableRow('Monthly fee', r'$5', 'Pay-per-lead'),
          _tableRow('Direct cash pay', '✓', '✕', aColor: SL.green, bColor: SL.redDark),
          _tableRow('Keep 100% tips', '✓', 'Partial', aColor: SL.green, divider: false),
        ],
      ),
    );
  }

  Widget _tableRow(String label, String a, String b,
      {bool header = false,
      Color aColor = SL.ink,
      Color bColor = SL.ink,
      bool divider = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        border: divider && !header ? const Border(top: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 13,
            child: Text(label,
                style: header
                    ? SL.manrope(12, weight: FontWeight.w800, color: SL.label)
                    : SL.manrope(12, weight: FontWeight.w600, color: SL.muted)),
          ),
          Expanded(
            flex: 10,
            child: Text(a,
                textAlign: TextAlign.center,
                style: SL.manrope(12, weight: FontWeight.w800, color: aColor)),
          ),
          Expanded(
            flex: 10,
            child: Text(b,
                textAlign: TextAlign.center,
                style: SL.manrope(12,
                    weight: header ? FontWeight.w800 : FontWeight.w700, color: bColor)),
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
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(label, style: SL.manrope(11, weight: FontWeight.w700, color: Colors.white)),
    );
  }
}

class _WhyRow extends StatelessWidget {
  const _WhyRow(this.icon, this.title, this.sub);
  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: SL.teal),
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

/// Shared $5/month plan card with floating badge (landing + plan screens).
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
