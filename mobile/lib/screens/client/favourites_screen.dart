import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// R — Favourite Workers. Backed by [CatalogController] against
/// `GET/POST/DELETE /api/favourites`, keyed by workerId.
class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key});

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogController>().loadFavourites();
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final favs = catalog.favourites;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(title: 'Favourites (${favs.length})'),
            Expanded(child: _body(catalog, favs)),
          ],
        ),
      ),
    );
  }

  Widget _body(CatalogController catalog, List<Pro> favs) {
    if (catalog.isLoadingFavourites && favs.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: SL.teal));
    }
    if (catalog.favouritesError != null && favs.isEmpty) {
      return SLEmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load favourites",
        subtitle: catalog.favouritesError,
      );
    }
    if (favs.isEmpty) {
      return _empty();
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
      itemCount: favs.length,
      separatorBuilder: (_, index) => const SizedBox(height: 11),
      itemBuilder: (context, i) => _FavCard(pro: favs[i]),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.favorite_border_rounded, size: 44, color: SL.faint),
          const SizedBox(height: 12),
          Text('No favourites yet', style: SL.manrope(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Tap the heart on a pro to save them here',
              style: SL.manrope(12.5, color: SL.hint)),
        ],
      ),
    );
  }
}

class _FavCard extends StatelessWidget {
  const _FavCard({required this.pro});
  final Pro pro;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          SLAvatar(pro.initials, gradient: pro.gradient, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Flexible(
                      child: Text('${pro.trade} · ',
                          style: SL.manrope(11.5, color: SL.muted),
                          overflow: TextOverflow.ellipsis),
                    ),
                    Builder(builder: (context) {
                      final revCount = int.tryParse(pro.reviews.split(' ').first) ?? 0;
                      if (revCount == 0) {
                        return Text('New', style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.muted));
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 11, color: SL.gold),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: pro.rating,
                                  style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.label)),
                              TextSpan(text: ' (${pro.reviews})'),
                            ]),
                            style: SL.manrope(11.5, color: SL.muted),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 3),
                Text('${pro.price} ${pro.priceLabel == 'visit fee' ? 'visit' : pro.priceLabel}',
                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () async {
              final catalog = context.read<CatalogController>();
              final stillFav = await catalog.toggleFavourite(pro);
              if (!context.mounted) return;
              if (stillFav && catalog.favouritesError != null) {
                slSnack(context, catalog.favouritesError ?? 'Could not update favourites',
                    icon: Icons.error_outline);
              } else if (!stillFav) {
                slSnack(context, '${pro.name} removed from favourites',
                    icon: Icons.favorite_border_rounded);
              }
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.favorite_rounded, size: 18, color: SL.heart),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              context.read<BookingController>().startFor(pro);
              Navigator.pushNamed(context, Routes.bookingTime);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: SL.teal,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('Book', style: SL.sora(12, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}
