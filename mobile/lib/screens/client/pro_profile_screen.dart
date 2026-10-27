import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'explore_screen.dart';

/// 03 — Worker Profile (client view).
class ProProfileScreen extends StatelessWidget {
  const ProProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pro = context.watch<CatalogController>().viewing;
    if (pro == null) {
      return const Scaffold(
        body: SafeArea(
          child: SLEmptyState(
            icon: Icons.person_off_outlined,
            title: 'Worker unavailable',
            subtitle: "We couldn't open this profile. Head back and pick a pro from the list.",
          ),
        ),
      );
    }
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
                                    Text(pro.distance.isEmpty ? pro.trade : '${pro.trade} · ${pro.distance}',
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
                              Builder(builder: (context) {
                                // The viewed worker's own status from the fetched
                                // profile — NOT the signed-in user's controller.
                                final verified = pro.verificationStatus == 'APPROVED';
                                if (!verified) return const SizedBox.shrink();
                                return SingleChildScrollView(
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
                                );
                              }),
                              const SizedBox(height: 14),
                              Builder(builder: (context) {
                                // Real aggregate from the search / profile
                                // response (avgRating, reviewCount). Neutral
                                // when the worker has no reviews yet.
                                final revCount = int.tryParse(pro.reviews.split(' ').first) ?? 0;
                                final ratingDisplay = revCount == 0 ? '—' : pro.rating;
                                final reviewsDisplay = pro.reviews;

                                return SLCard(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: Row(
                                    children: [
                                      SLStatCell(ratingDisplay, 'Rating', valueColor: SL.teal),
                                      SLStatCell(reviewsDisplay, 'Reviews'),
                                      SLStatCell(
                                          '${context.watch<GigController>().browseGigs.where((g) => g.workerName == pro.name).fold(0, (s, g) => s + g.bookingsCount)}',
                                          'Jobs done',
                                          divider: false),
                                    ],
                                  ),
                                );
                              }),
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
                              Builder(builder: (context) {
                                final gigs = context
                                    .watch<GigController>()
                                    .browseGigs
                                    .where((g) => g.workerName == pro.name && g.isActive)
                                    .toList();
                                if (gigs.isEmpty) {
                                  return SLCard(
                                    child: Text('No gigs listed yet.',
                                        style: SL.manrope(13, color: SL.hint)),
                                  );
                                }
                                return Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: SL.cardShadow,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < gigs.length; i++)
                                        _GigRow(
                                          gig: gigs[i],
                                          divider: i != gigs.length - 1,
                                          onTapDetail: () => showGigDetailSheet(context, gigs[i]),
                                          onTapBook: () {
                                            final bookingCtl = context.read<BookingController>();
                                            bookingCtl.startFor(pro);
                                            bookingCtl.update((d) {
                                              d.gigId = gigs[i].id;
                                              d.issueType = gigs[i].title;
                                              d.description = '';
                                              final priceVal = double.tryParse(gigs[i].price.replaceAll(RegExp(r'[^\d.]'), ''));
                                              if (priceVal != null && priceVal > 0) {
                                                d.visitFee = priceVal;
                                                d.repairEst = 0;
                                              }
                                            });
                                            Navigator.pushNamed(context, Routes.bookingTime);
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              }),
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
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews,
                                        arguments: {'workerId': pro.id}),
                                    child: Text('See all',
                                        style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Full review list + distribution live on the
                              // dedicated Reviews screen ("See all" above,
                              // GET /workers/:id/reviews[/summary]).
                              SLCard(
                                child: Text(
                                  int.tryParse(pro.reviews.split(' ').first) == 0
                                      ? 'No reviews yet.'
                                      : 'Tap "See all" for ${pro.reviews}.',
                                  style: SL.manrope(13, color: SL.hint),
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
              onTap: () async {
                final catalog = context.read<CatalogController>();
                final added = await catalog.toggleFavourite(pro);
                if (!context.mounted) return;
                if (catalog.favouritesError != null) {
                  slSnack(context, catalog.favouritesError ?? 'Could not update favourites',
                      icon: Icons.error_outline);
                  return;
                }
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
          borderRadius: BorderRadius.circular(SL.rCardLg),
          boxShadow: SL.floatShadow,
        ),
        child: GestureDetector(
          onTap: () => Navigator.pushNamed(context, Routes.chat,
              arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade}),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SL.teal,
              borderRadius: BorderRadius.circular(13),
              boxShadow: SL.ctaShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                Text('Message ${pro.name.split(' ').first}', style: SL.sora(14.5, color: Colors.white)),
              ],
            ),
          ),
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

class _GigRow extends StatelessWidget {
  const _GigRow({
    required this.gig,
    required this.divider,
    required this.onTapDetail,
    required this.onTapBook,
  });
  final ServiceGig gig;
  final bool divider;
  final VoidCallback onTapDetail;
  final VoidCallback onTapBook;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onTapDetail,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(gig.title, style: SL.manrope(13.5, weight: FontWeight.w700)),
                  Text(gig.price, style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onTapBook,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(10)),
              child: Text('Book', style: SL.sora(12, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

