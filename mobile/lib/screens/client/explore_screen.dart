import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../services/mock_services.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';
import '../../widgets/sl_text_field.dart';

/// 02 — Explore / Search Results. The search box, service chips and sort chips
/// all filter/reorder the live pro list; Book seeds the booking draft.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _subFilters = ['All', 'Leak Repair', 'Drain Cleaning', 'Water Heater', 'Emergency'];
  // Keyword sets matched against each pro's trade + bio + response time.
  static const List<List<String>?> _subFilterKeywords = [
    null,
    ['leak', 'pipe', 'plumb'],
    ['drain', 'plumb', 'pipe'],
    ['water', 'heater'],
    ['emergency'],
  ];
  static const _sorts = ['Highest rated', 'Nearest', 'Available now', 'Price'];

  final _catalog = CatalogService();
  final _search = TextEditingController();
  int _subFilter = 0;
  int _sort = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Pro> get _results {
    var list = _catalog.searchPros(_search.text);

    final keywords = _subFilterKeywords[_subFilter];
    if (keywords != null) {
      list = list.where((p) {
        final hay = '${p.trade} ${p.bio} ${p.response}'.toLowerCase();
        return keywords.any(hay.contains);
      }).toList();
    }

    list = [...list];
    switch (_sort) {
      case 0:
        list.sort((a, b) => _num(b.rating).compareTo(_num(a.rating)));
      case 1:
        list.sort((a, b) => _num(a.distance).compareTo(_num(b.distance)));
      case 2:
        list.sort((a, b) => _respRank(a.response).compareTo(_respRank(b.response)));
      case 3:
        list.sort((a, b) => _num(a.price).compareTo(_num(b.price)));
    }
    return list;
  }

  static double _num(String s) =>
      double.tryParse(RegExp(r'[\d.]+').firstMatch(s)?.group(0) ?? '') ?? 0;

  static int _respRank(String r) {
    final s = r.toLowerCase();
    if (s.contains('30 min')) return 0;
    if (s.contains('1 hr')) return 1;
    if (s.contains('2 hr')) return 2;
    if (s.contains('same day')) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                _header(context),
                _sortRow(),
                Expanded(
                  child: results.isEmpty
                      ? _empty()
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
                          children: [
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                    text: '${results.length} professional${results.length == 1 ? '' : 's'}',
                                    style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.ink)),
                                const TextSpan(text: ' found near you'),
                              ]),
                              style: SL.manrope(12.5, color: SL.muted),
                            ),
                            const SizedBox(height: 10),
                            for (final pro in results) ...[
                              _ProCard(pro: pro),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.explore),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded, size: 44, color: SL.faint),
          const SizedBox(height: 12),
          Text('No pros match your filters', style: SL.manrope(14, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Try a different name, service or trade', style: SL.manrope(12.5, color: SL.hint)),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 0, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 22),
            child: Row(
              children: [
                const SLBackButton(),
                const SizedBox(width: 10),
                Expanded(
                  child: SLTextField(
                    controller: _search,
                    icon: Icons.search_rounded,
                    hint: 'Search by name or service…',
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.tune_rounded, size: 17, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          SizedBox(
            height: 33,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 22),
              itemCount: _subFilters.length,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (context, i) => SLHeaderPill(
                _subFilters[i],
                selected: i == _subFilter,
                onTap: () => setState(() => _subFilter = i),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sortRow() {
    return SizedBox(
      height: 33 + 18,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
        itemCount: _sorts.length,
        separatorBuilder: (_, index) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final selected = i == _sort;
          return GestureDetector(
            onTap: () => setState(() => _sort = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? SL.navy : Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: selected ? null : Border.all(color: SL.border),
              ),
              child: Row(
                children: [
                  if (i == 0) ...[
                    const Icon(Icons.star_rounded, size: 11, color: SL.gold),
                    const SizedBox(width: 5),
                  ],
                  Text(_sorts[i],
                      style: SL.manrope(11.5,
                          weight: FontWeight.w700, color: selected ? Colors.white : SL.label)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.pro});
  final Pro pro;

  @override
  Widget build(BuildContext context) {
    final isFav = context.watch<CatalogController>().isFavourite(pro);
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SLAvatar(pro.initials, gradient: pro.gradient, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(pro.name,
                              style: SL.manrope(15, weight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 6),
                        const SLVerifiedIcon(),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(pro.trade, style: SL.manrope(12.5, color: SL.muted)),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, size: 12, color: SL.gold),
                        const SizedBox(width: 3),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: pro.rating,
                                style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.body)),
                            TextSpan(text: ' (${pro.reviews})'),
                          ]),
                          style: SL.manrope(11.5, color: SL.body),
                        ),
                        const SizedBox(width: 10),
                        Text(pro.distance, style: SL.manrope(11.5, color: SL.body)),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text('responds ${pro.response}',
                              style: SL.manrope(11.5, color: SL.body),
                              overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(pro.price, style: SL.sora(16, weight: FontWeight.w800, color: SL.teal)),
                  Text(pro.priceLabel, style: SL.manrope(10.5, color: SL.hint)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(pro.bio, style: SL.manrope(12.5, color: SL.body, height: 1.5)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _smallButton(context, 'Book Now', filled: true, onTap: () {
                  context.read<BookingController>().startFor(pro);
                  Navigator.pushNamed(context, Routes.bookingTime);
                }),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _smallButton(context, 'Message',
                    filled: false, onTap: () => Navigator.pushNamed(context, Routes.chat)),
              ),
              const SizedBox(width: 9),
              GestureDetector(
                onTap: () {
                  final added = context.read<CatalogController>().toggleFavourite(pro);
                  slSnack(context,
                      added ? '${pro.name} added to favourites' : '${pro.name} removed from favourites',
                      icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded);
                },
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isFav ? SL.redBg : Colors.white,
                    border: Border.all(color: isFav ? SL.redBorder : SL.border),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 17, color: isFav ? SL.heart : SL.hint),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallButton(BuildContext context, String label,
      {required bool filled, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: SL.teal, width: 1.4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label, style: SL.sora(13, color: filled ? Colors.white : SL.teal)),
      ),
    );
  }
}
