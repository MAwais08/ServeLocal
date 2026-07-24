import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 03 — Worker Profile (client view).
class ProProfileScreen extends StatelessWidget {
  const ProProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<CatalogController>().viewing;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _cover(context, pro),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Transform.translate(
                          offset: const Offset(0, -34),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              SLAvatar(pro.initials,
                                  gradient: pro.gradient,
                                  size: 76,
                                  radius: 22,
                                  fontSize: 24,
                                  border: Border.all(color: SL.bg, width: 3)),
                              const SizedBox(width: 13),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(pro.name, style: SL.sora(19, spacing: -.3)),
                                    Text('${pro.trade} · San Francisco',
                                        style: SL.manrope(12.5, color: SL.muted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(0, -20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: const [
                                    SLBadge('Verified',
                                        color: SL.tealDeep, icon: Icons.check_rounded),
                                    SizedBox(width: 7),
                                    _WhiteBadge(icon: Icons.shield_outlined, label: 'BG Checked'),
                                    SizedBox(width: 7),
                                    _WhiteBadge(label: 'Licensed'),
                                    SizedBox(width: 7),
                                    _WhiteBadge(label: 'Insured'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              SLCard(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Row(
                                  children: [
                                    SLStatCell(pro.rating, 'Rating', valueColor: SL.teal),
                                    SLStatCell(pro.reviews, 'Reviews'),
                                    const SLStatCell('340+', 'Jobs done', divider: false),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text('About', style: SL.sora(15.5)),
                              const SizedBox(height: 6),
                              Text(
                                pro.bio,
                                style: SL.manrope(13, color: SL.body, height: 1.6),
                              ),
                              const SizedBox(height: 18),
                              Text('Services & pricing', style: SL.sora(15.5)),
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: SL.cardShadow,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: const [
                                    _ServiceRow('Leak & pipe repair', r'from $95'),
                                    _ServiceRow('Water heater install', r'from $280'),
                                    _ServiceRow('Drain unclogging', r'from $120', divider: false),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text('Portfolio · Before / After', style: SL.sora(15.5)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(child: _portfolioTile('Before', dark: true)),
                                  const SizedBox(width: 10),
                                  Expanded(child: _portfolioTile('After', dark: false)),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Expanded(child: Text('Reviews', style: SL.sora(15.5))),
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews),
                                    child: Text('See all',
                                        style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SLCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                            child: Text('Jenna T.',
                                                style:
                                                    SL.manrope(13.5, weight: FontWeight.w800))),
                                        Text('2 days ago',
                                            style: SL.manrope(11.5, color: SL.hint)),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    const SLStars(filled: 5, size: 12),
                                    const SizedBox(height: 7),
                                    Text(
                                      'Showed up early, fixed our kitchen leak in 30 minutes, and cleaned up after. Paid in cash — no fees, no surprises.',
                                      style: SL.manrope(12.5, color: SL.body, height: 1.55),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _bottomBar(context, pro),
          ],
        ),
      ),
    );
  }

  Widget _cover(BuildContext context, Pro pro) {
    final isFav = context.watch<CatalogController>().isFavourite(pro);
    return SizedBox(
      height: 150 + MediaQuery.paddingOf(context).top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const SLPhotoPlaceholder(height: double.infinity),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 16,
            child: const SLBackButton(dark: true),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            right: 16,
            child: GestureDetector(
              onTap: () {
                final added = context.read<CatalogController>().toggleFavourite(pro);
                slSnack(context,
                    added
                        ? '${pro.name} added to favourites'
                        : '${pro.name} removed from favourites',
                    icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded);
              },
              child: Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: Color(0x8C122028), shape: BoxShape.circle),
                child: Icon(isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 16, color: isFav ? SL.heart : Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _portfolioTile(String label, {required bool dark}) {
    return SizedBox(
      height: 110,
      child: Stack(
        children: [
          SLPhotoPlaceholder(height: 110, radius: 14, greenish: !dark),
          Positioned(
            left: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: dark ? const Color(0xB3122028) : SL.teal,
                borderRadius: BorderRadius.circular(6),
              ),
              child:
                  Text(label, style: SL.manrope(10, weight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context, Pro pro) {
    return Container(
      padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.paddingOf(context).bottom + 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00F4F7F8), SL.bg],
          stops: [0, .3],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: SL.floatShadow,
        ),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Visit fee', style: SL.manrope(11, color: SL.hint)),
                Text(pro.price, style: SL.sora(19, weight: FontWeight.w800)),
              ],
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, Routes.chat),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  border: Border.all(color: SL.teal, width: 1.4),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: SL.teal),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () {
                context.read<BookingController>().startFor(pro);
                Navigator.pushNamed(context, Routes.bookingTime);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                decoration: BoxDecoration(
                  color: SL.teal,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: SL.ctaShadow,
                ),
                child: Text('Book Now', style: SL.sora(14.5, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WhiteBadge extends StatelessWidget {
  const _WhiteBadge({this.icon, required this.label});
  final IconData? icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: SL.border),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: SL.label), const SizedBox(width: 5)],
          Text(label, style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.label)),
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow(this.label, this.price, {this.divider = true});
  final String label;
  final String price;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: SL.manrope(13.5, weight: FontWeight.w700))),
          Text(price, style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
        ],
      ),
    );
  }
}
