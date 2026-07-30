import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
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

enum ExploreTab { gigs, directBookings }

class _ExploreScreenState extends State<ExploreScreen> {
  ExploreTab _exploreTab = ExploreTab.gigs;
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
  static const List<IconData> _subFilterIcons = [
    Icons.grid_view_rounded,
    Icons.water_drop_rounded,
    Icons.plumbing_rounded,
    Icons.local_fire_department_rounded,
    Icons.bolt_rounded,
  ];
  static const List<IconData> _sortIcons = [
    Icons.star_rounded,
    Icons.near_me_rounded,
    Icons.bolt_rounded,
    Icons.attach_money_rounded,
  ];

  final _catalog = CatalogService();
  final _search = TextEditingController();
  int _subFilter = 0;
  int _sort = 0;
  String? _categoryFilter;
  double? _maxDistance;
  double? _maxPrice;
  double? _minRating;
  String? _responseFilter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ServiceGig> get _gigsResults {
    var list = MockData.mockGigs;
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((g) =>
          g.title.toLowerCase().contains(q) ||
          g.category.toLowerCase().contains(q) ||
          g.description.toLowerCase().contains(q) ||
          g.workerName.toLowerCase().contains(q)).toList();
    }

    if (_subFilter > 0 && _subFilter < _subFilters.length) {
      final sf = _subFilters[_subFilter].toLowerCase();
      list = list.where((g) {
        final hay = '${g.title} ${g.category} ${g.description}'.toLowerCase();
        return hay.contains(sf);
      }).toList();
    }

    if (_categoryFilter != null && _categoryFilter != 'All') {
      final cat = _categoryFilter!.toLowerCase();
      list = list.where((g) {
        final hay = '${g.category} ${g.title}'.toLowerCase();
        return hay.contains(cat);
      }).toList();
    }

    if (_maxPrice != null) {
      list = list.where((g) => _num(g.price) <= _maxPrice!).toList();
    }

    if (_minRating != null) {
      list = list.where((g) => g.workerRating >= _minRating!).toList();
    }

    return list;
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

    if (_categoryFilter != null && _categoryFilter != 'All') {
      final cat = _categoryFilter!.toLowerCase();
      list = list.where((p) {
        final hay = '${p.trade} ${p.bio}'.toLowerCase();
        if (cat.contains('plumb')) return hay.contains('plumb') || hay.contains('pipe');
        if (cat.contains('electric')) return hay.contains('electric') || hay.contains('wire');
        if (cat.contains('clean')) return hay.contains('clean');
        if (cat.contains('lawn')) return hay.contains('lawn') || hay.contains('landscap') || hay.contains('mow');
        if (cat.contains('carpent')) return hay.contains('carpent') || hay.contains('deck') || hay.contains('shelf');
        if (cat.contains('tutor')) return hay.contains('tutor') || hay.contains('teach') || hay.contains('physics');
        if (cat.contains('ac') || cat.contains('hvac')) return hay.contains('ac') || hay.contains('hvac') || hay.contains('heat');
        if (cat.contains('paint')) return hay.contains('paint');
        if (cat.contains('appliance')) return hay.contains('appliance') || hay.contains('repair') || hay.contains('washer');
        return hay.contains(cat);
      }).toList();
    }

    if (_maxDistance != null) {
      list = list.where((p) => _num(p.distance) <= _maxDistance!).toList();
    }

    if (_maxPrice != null) {
      list = list.where((p) => _num(p.price) <= _maxPrice!).toList();
    }

    if (_minRating != null) {
      list = list.where((p) => _num(p.rating) >= _minRating!).toList();
    }

    if (_responseFilter != null) {
      list = list.where((p) => p.response.toLowerCase().contains(_responseFilter!.toLowerCase())).toList();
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                _header(context),
                if (_exploreTab == ExploreTab.gigs) _sortRow(),
                Expanded(
                  child: _exploreTab == ExploreTab.gigs
                      ? (_gigsResults.isEmpty
                          ? _empty()
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
                              children: [
                                Text.rich(
                                  TextSpan(children: [
                                    TextSpan(
                                        text: '${_gigsResults.length} service gig${_gigsResults.length == 1 ? '' : 's'}',
                                        style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.ink)),
                                    const TextSpan(text: ' available near you'),
                                  ]),
                                  style: SL.manrope(12.5, color: SL.muted),
                                ),
                                const SizedBox(height: 10),
                                for (final gig in _gigsResults) ...[
                                  _GigCard(
                                    gig: gig,
                                    onTapDetail: () => _showGigDetailSheet(context, gig),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                              ],
                            ))
                      : _directBookingsView(context),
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
    final hasActiveFilters = (_categoryFilter != null ||
        _maxDistance != null ||
        _maxPrice != null ||
        _minRating != null ||
        _responseFilter != null);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 12, 0, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Segmented Control Tab Switcher
          Padding(
            padding: const EdgeInsets.only(right: 22),
            child: Container(
              padding: const EdgeInsets.all(3.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white.withValues(alpha: .15), width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _exploreTab = ExploreTab.gigs),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _exploreTab == ExploreTab.gigs ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: _exploreTab == ExploreTab.gigs
                              ? const [
                                  BoxShadow(
                                    color: Color(0x2E000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          'Service Gigs',
                          style: SL.sora(12.5,
                              weight: _exploreTab == ExploreTab.gigs ? FontWeight.w800 : FontWeight.w700,
                              color: _exploreTab == ExploreTab.gigs ? SL.teal : Colors.white),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _exploreTab = ExploreTab.directBookings),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _exploreTab == ExploreTab.directBookings ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: _exploreTab == ExploreTab.directBookings
                              ? const [
                                  BoxShadow(
                                    color: Color(0x2E000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          'Direct Bookings',
                          style: SL.sora(12.5,
                              weight: _exploreTab == ExploreTab.directBookings ? FontWeight.w800 : FontWeight.w700,
                              color: _exploreTab == ExploreTab.directBookings ? SL.teal : Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_exploreTab == ExploreTab.gigs) ...[
            const SizedBox(height: 16),
            // Search Bar & Filter Action Button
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
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showFilterSheet(context),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: hasActiveFilters ? Colors.white : Colors.white.withValues(alpha: .18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: hasActiveFilters ? Colors.white : Colors.white.withValues(alpha: .25),
                              width: 1.2,
                            ),
                            boxShadow: hasActiveFilters
                                ? const [
                                    BoxShadow(
                                      color: Color(0x26000000),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            size: 18,
                            color: hasActiveFilters ? SL.teal : Colors.white,
                          ),
                        ),
                        if (hasActiveFilters)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: SL.gold,
                                shape: BoxShape.circle,
                                border: Border.all(color: SL.teal, width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Sub-Filters Horizontal Selector
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 22),
                itemCount: _subFilters.length,
                separatorBuilder: (_, index) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final selected = i == _subFilter;
                  return GestureDetector(
                    onTap: () => setState(() => _subFilter = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? Colors.white : Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: selected ? Colors.white : Colors.white.withValues(alpha: .12),
                          width: 1,
                        ),
                        boxShadow: selected
                            ? const [
                                BoxShadow(
                                  color: Color(0x2E000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _subFilterIcons[i],
                            size: 13,
                            color: selected ? SL.teal : Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _subFilters[i],
                            style: SL.sora(12,
                                weight: selected ? FontWeight.w800 : FontWeight.w600,
                                color: selected ? SL.teal : Colors.white),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sortRow() {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sort_rounded, size: 14, color: SL.muted),
              const SizedBox(width: 5),
              Text('SORT BY', style: SL.sora(10.5, weight: FontWeight.w800, color: SL.muted)),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _sorts.length,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final selected = i == _sort;
                final iconColor = selected
                    ? (i == 0 ? SL.gold : Colors.white)
                    : (i == 0 ? SL.gold : SL.teal);
                return GestureDetector(
                  onTap: () => setState(() => _sort = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected ? SL.navy : Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: selected ? SL.navy : SL.border, width: 1.2),
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                  color: Color(0x1A082C34),
                                  blurRadius: 8,
                                  offset: Offset(0, 3))
                            ]
                          : const [
                              BoxShadow(
                                  color: Color(0x08000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1))
                            ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_sortIcons[i], size: 13, color: iconColor),
                        const SizedBox(width: 6),
                        Text(
                          _sorts[i],
                          style: SL.manrope(11.5,
                              weight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? Colors.white : SL.navy),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    const categories = [
      'All',
      'Plumbing',
      'Electrical',
      'Cleaning',
      'AC Repair',
      'Carpentry',
      'Painting',
      'Lawn Care',
      'Appliance Repair',
      'Tutoring'
    ];
    const categoryIcons = <String, IconData>{
      'All': Icons.grid_view_rounded,
      'Plumbing': Icons.plumbing_rounded,
      'Electrical': Icons.bolt_rounded,
      'Cleaning': Icons.cleaning_services_rounded,
      'AC Repair': Icons.ac_unit_rounded,
      'Carpentry': Icons.handyman_rounded,
      'Painting': Icons.format_paint_rounded,
      'Lawn Care': Icons.grass_rounded,
      'Appliance Repair': Icons.kitchen_rounded,
      'Tutoring': Icons.menu_book_rounded,
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          int countActive() {
            int c = 0;
            if (_categoryFilter != null) c++;
            if (_maxDistance != null) c++;
            if (_maxPrice != null) c++;
            if (_minRating != null) c++;
            if (_responseFilter != null) c++;
            return c;
          }

          final activeCount = countActive();

          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
            padding: EdgeInsets.fromLTRB(22, 16, 22, MediaQuery.paddingOf(ctx).bottom + 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: SL.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Filter Professionals',
                        style: SL.sora(18, weight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (activeCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: SL.teal.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '$activeCount active',
                          style: SL.manrope(11, weight: FontWeight.w800, color: SL.teal),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (activeCount > 0)
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _categoryFilter = null;
                            _maxDistance = null;
                            _maxPrice = null;
                            _minRating = null;
                            _responseFilter = null;
                          });
                          setSheetState(() {});
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.refresh_rounded, size: 14, color: SL.teal),
                            const SizedBox(width: 4),
                            Text('Reset all', style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Service Category', style: SL.sora(13, weight: FontWeight.w800, color: SL.navy)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: categories.length,
                            separatorBuilder: (_, index) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final cat = categories[i];
                              final selected = (_categoryFilter == null && i == 0) || _categoryFilter == cat;
                              final icon = categoryIcons[cat] ?? Icons.category_rounded;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _categoryFilter = (i == 0 ? null : cat));
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: selected ? const Color(0xFFE0F2F1) : SL.bg,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                        color: selected ? SL.teal : SL.border,
                                        width: selected ? 1.6 : 1),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x180097A7),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(icon, size: 14, color: selected ? SL.teal : SL.muted),
                                      const SizedBox(width: 6),
                                      Text(
                                        cat,
                                        style: SL.manrope(12,
                                            weight: selected ? FontWeight.w800 : FontWeight.w600,
                                            color: selected ? SL.navy : SL.label),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Distance Radius', style: SL.sora(13, weight: FontWeight.w800, color: SL.navy)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 5,
                            separatorBuilder: (_, index) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final vals = [null, 1.0, 2.0, 3.0, 5.0];
                              final val = vals[i];
                              final selected = _maxDistance == val;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _maxDistance = val);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected ? const Color(0xFFE0F2F1) : SL.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: selected ? SL.teal : SL.border,
                                        width: selected ? 1.6 : 1),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x180097A7),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null,
                                  ),
                                  child: Text(
                                    val == null ? 'Any distance' : '<${val.toInt()} mi',
                                    style: SL.manrope(12,
                                        weight: selected ? FontWeight.w800 : FontWeight.w600,
                                        color: selected ? SL.navy : SL.label),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Max Visit Fee', style: SL.sora(13, weight: FontWeight.w800, color: SL.navy)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 4,
                            separatorBuilder: (_, index) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final vals = [null, 60.0, 75.0, 90.0];
                              final val = vals[i];
                              final selected = _maxPrice == val;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _maxPrice = val);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected ? const Color(0xFFE0F2F1) : SL.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: selected ? SL.teal : SL.border,
                                        width: selected ? 1.6 : 1),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x180097A7),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null,
                                  ),
                                  child: Text(
                                    val == null ? 'Any price' : '<\$${val.toInt()}',
                                    style: SL.manrope(12,
                                        weight: selected ? FontWeight.w800 : FontWeight.w600,
                                        color: selected ? SL.navy : SL.label),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Minimum Rating', style: SL.sora(13, weight: FontWeight.w800, color: SL.navy)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 4,
                            separatorBuilder: (_, index) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final vals = [null, 4.5, 4.8, 4.9];
                              final val = vals[i];
                              final selected = _minRating == val;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _minRating = val);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected ? const Color(0xFFE0F2F1) : SL.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: selected ? SL.teal : SL.border,
                                        width: selected ? 1.6 : 1),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x180097A7),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (val != null) ...[
                                        const Icon(Icons.star_rounded, size: 13, color: SL.gold),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        val == null ? 'Any rating' : '$val+ ★',
                                        style: SL.manrope(12,
                                            weight: selected ? FontWeight.w800 : FontWeight.w600,
                                            color: selected ? SL.navy : SL.label),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Response Time', style: SL.sora(13, weight: FontWeight.w800, color: SL.navy)),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 4,
                            separatorBuilder: (_, index) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final vals = [null, '30 min', '1 hr', 'same day'];
                              final val = vals[i];
                              final selected = _responseFilter == val;
                              final label = val == null
                                  ? 'Any time'
                                  : (val == '30 min' ? '<30 min' : (val == '1 hr' ? '<1 hr' : 'Same day'));
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _responseFilter = val);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected ? const Color(0xFFE0F2F1) : SL.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: selected ? SL.teal : SL.border,
                                        width: selected ? 1.6 : 1),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                                color: Color(0x180097A7),
                                                blurRadius: 6,
                                                offset: Offset(0, 2))
                                          ]
                                        : null,
                                  ),
                                  child: Text(
                                    label,
                                    style: SL.manrope(12,
                                        weight: selected ? FontWeight.w800 : FontWeight.w600,
                                        color: selected ? SL.navy : SL.label),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (_results.isNotEmpty)
                  SLPrimaryButton(
                    'Show ${_results.length} Professional${_results.length == 1 ? '' : 's'}',
                    onTap: () => Navigator.pop(ctx),
                  )
                else
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _categoryFilter = null;
                        _maxDistance = null;
                        _maxPrice = null;
                        _minRating = null;
                        _responseFilter = null;
                      });
                      setSheetState(() {});
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFFB74D)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFE65100)),
                          const SizedBox(width: 8),
                          Text(
                            'No Pros Match — Tap to Reset Filters',
                            style: SL.manrope(13, weight: FontWeight.w800, color: const Color(0xFFE65100)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _directBookingsView(BuildContext context) {
    final controller = context.watch<BookingController>();
    final upcoming = controller.upcoming;
    final past = controller.past;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
      children: [
        if (upcoming.isNotEmpty) ...[
          const SLSectionLabel('Upcoming'),
          const SizedBox(height: 10),
          for (final b in upcoming) ...[
            _upcomingCard(context, b),
            const SizedBox(height: 12),
          ],
        ] else ...[
          SLEmptyState(
            icon: Icons.event_available_outlined,
            title: 'No upcoming bookings',
            subtitle: 'Book a trusted local pro and your appointments will show up here.',
            action: SizedBox(
              width: 190,
              child: SLPrimaryButton('Explore pros',
                  onTap: () => setState(() => _exploreTab = ExploreTab.gigs)),
            ),
          ),
        ],
        const SizedBox(height: 10),
        const SLSectionLabel('Past'),
        const SizedBox(height: 10),
        for (final b in past) ...[
          _reviewedCard(context, b),
          const SizedBox(height: 12),
        ],
        for (final booking in MockData.pastBookings) ...[
          _pastMockCard(context, booking),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _upcomingCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    final firstName = b.pro.name.split(' ').first;
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text(b.service, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              _statusBadge(b.status),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${b.dateLabel} · ${b.timeLabel}',
                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label)),
                const SizedBox(height: 4),
                Text(b.address, style: SL.manrope(12.5, color: SL.body)),
                if (b.status == BookingStatus.pending) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 12, color: SL.amber),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text("Awaiting $firstName's confirmation",
                            overflow: TextOverflow.ellipsis,
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.amber)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (b.status == BookingStatus.proposed)
            _proposal(context, b, controller, firstName)
          else if (b.status == BookingStatus.confirmed)
            Column(
              children: [
                GestureDetector(
                  onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.review);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(11)),
                    child: Text('✓ Complete & Review', style: SL.sora(13, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _cardBtn('View Details', filled: false, onTap: () {
                        controller.select(b);
                        Navigator.pushNamed(context, Routes.bookingDetail);
                      }),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _cardBtn('Message', filled: false,
                          onTap: () => Navigator.pushNamed(context, Routes.chat)),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _cardBtn('View Details', filled: true, onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.bookingDetail);
                  }),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _cardBtn('Message', filled: false,
                      onTap: () => Navigator.pushNamed(context, Routes.chat)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _proposal(BuildContext context, Booking b, BookingController controller, String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SL.teal.withValues(alpha: .25)),
          ),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$firstName suggested a new time: '),
              TextSpan(
                  text: '${b.proposedDate} · ${b.proposedTime}',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealText)),
            ]),
            style: SL.manrope(12, color: SL.body, height: 1.5),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _cardBtn('Accept new time', filled: true, onTap: () {
                controller.acceptProposal(b);
                slSnack(context, 'Booking confirmed for ${b.timeLabel}');
              }),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _cardBtn('Decline', filled: false, danger: true, onTap: () {
                controller.declineProposal(b);
                slSnack(context, 'Proposed time declined', icon: Icons.cancel_outlined);
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statusBadge(BookingStatus s) => switch (s) {
        BookingStatus.confirmed => const SLStatusBadge.confirmed(),
        BookingStatus.pending => const SLStatusBadge.requested(),
        BookingStatus.proposed => const SLStatusBadge.proposed(),
        BookingStatus.declined => const SLStatusBadge.declined(),
        BookingStatus.awaitingClientReview => const SLStatusBadge.confirmed(),
        BookingStatus.past => const SLStatusBadge.confirmed(),
      };

  Widget _cardBtn(String label,
      {required bool filled, bool danger = false, required VoidCallback onTap}) {
    final fg = danger ? SL.redDark : (filled ? Colors.white : SL.label);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label, style: SL.sora(13, color: fg)),
      ),
    );
  }

  Widget _reviewedCard(BuildContext context, Booking b) {
    return SLCard(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text('${b.service} · ${b.dateLabel}', style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('\$${b.total.toStringAsFixed(0)}', style: SL.sora(14, weight: FontWeight.w800)),
                  Text('cash paid',
                      style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (b.reviewed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 14, color: SL.teal),
                  const SizedBox(width: 6),
                  Text('Completed & reviewed',
                      style: SL.manrope(12, weight: FontWeight.w700, color: SL.tealText)),
                ],
              ),
            )
          else
            _cardBtn('Leave Review', filled: true, onTap: () {
              context.read<BookingController>().select(b);
              Navigator.pushNamed(context, Routes.review);
            }),
        ],
      ),
    );
  }

  Widget _pastMockCard(BuildContext context, dynamic booking) {
    return SLCard(
      radius: 18,
      child: Column(
        children: [
          Row(
            children: [
              SLAvatar(booking.initials, gradient: booking.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text(booking.job, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(booking.amount, style: SL.sora(14, weight: FontWeight.w800)),
                  Text('cash paid',
                      style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    final matches = MockData.pros.where((p) => p.name == booking.name);
                    if (matches.isNotEmpty) {
                      context.read<BookingController>().startFor(matches.first);
                    }
                    Navigator.pushNamed(context, Routes.bookingTime);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: SL.teal, width: 1.4),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text('Book Again', style: SL.sora(12.5, color: SL.teal)),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.review),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: SL.border, width: 1.4),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text('Leave Review', style: SL.sora(12.5, color: SL.label)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GigCard extends StatelessWidget {
  const _GigCard({required this.gig, required this.onTapDetail});
  final ServiceGig gig;
  final VoidCallback onTapDetail;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: SL.teal.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.build_circle_outlined, size: 13, color: SL.tealDeep),
                    const SizedBox(width: 5),
                    Text(gig.category,
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
                  ],
                ),
              ),
              const Spacer(),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: gig.price, style: SL.sora(17, weight: FontWeight.w800, color: SL.teal)),
                  TextSpan(text: ' ${gig.priceType.toLowerCase()}', style: SL.manrope(11, color: SL.muted)),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onTapDetail,
            child: Text(
              gig.title,
              style: SL.sora(15.5, weight: FontWeight.w800, color: SL.ink),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            gig.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SL.manrope(12.5, color: SL.body, height: 1.45),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      gradient: SL.avatarTeal,
                      shape: BoxShape.circle,
                    ),
                    child: Text(gig.workerAvatar,
                        style: SL.sora(13, weight: FontWeight.w800, color: Colors.white)),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4CAF50),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(gig.workerName,
                              style: SL.manrope(13, weight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 4),
                        const SLVerifiedIcon(),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded, size: 14, color: SL.amber),
                        const SizedBox(width: 3),
                        Text(
                          '${gig.workerRating} (${gig.reviewCount})',
                          style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.ink),
                        ),
                        const SizedBox(width: 8),
                        Text('·  ${gig.turnaround}',
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (gig.whatsIncluded.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: gig.whatsIncluded.take(2).map((item) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: SL.bgSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SL.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 12, color: SL.teal),
                      const SizedBox(width: 4),
                      Text(item, style: SL.manrope(11, weight: FontWeight.w600, color: SL.body)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1, color: SL.divider),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () {
                    final bookingCtl = context.read<BookingController>();
                    bookingCtl.startFor(Pro(
                      name: gig.workerName,
                      initials: gig.workerAvatar,
                      gradient: SL.avatarTeal,
                      trade: gig.category,
                      rating: gig.workerRating.toString(),
                      reviews: '${gig.reviewCount} reviews',
                      distance: '2.5 mi',
                      response: gig.turnaround,
                      price: gig.price,
                      bio: gig.workerBio,
                    ));
                    bookingCtl.update((d) { d.issueType = gig.title; });
                    Navigator.pushNamed(context, Routes.bookingTime);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: SL.teal,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text('Book Now', style: SL.sora(12.5, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: onTapDetail,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: SL.border, width: 1.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.article_outlined, size: 15, color: SL.ink),
                        const SizedBox(width: 6),
                        Text('View Details', style: SL.sora(12.5, color: SL.ink)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, Routes.messages),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: SL.teal.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: SL.teal),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _showGigDetailSheet(BuildContext context, ServiceGig gig) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 4.5,
            decoration: BoxDecoration(
              color: SL.border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.build_circle_outlined, size: 14, color: SL.tealDeep),
                          const SizedBox(width: 6),
                          Text(gig.category,
                              style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: SL.teal,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(gig.price,
                          style: SL.sora(16, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(gig.title, style: SL.sora(18, weight: FontWeight.w800, color: SL.ink)),
                const SizedBox(height: 10),
                Text(gig.description, style: SL.manrope(13.5, color: SL.body, height: 1.55)),
                const SizedBox(height: 20),
                const SLSectionLabel('What\'s Included in this Service'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SL.bgSubtle,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SL.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final item in gig.whatsIncluded) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.check_circle_rounded, size: 18, color: SL.teal),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(item,
                                    style: SL.manrope(13, weight: FontWeight.w700, color: SL.ink)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const SLSectionLabel('About the Service Professional'),
                const SizedBox(height: 12),
                SLCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  gradient: SL.avatarTeal,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(gig.workerAvatar,
                                    style: SL.sora(16, weight: FontWeight.w800, color: Colors.white)),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF4CAF50),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(gig.workerName,
                                          style: SL.manrope(15, weight: FontWeight.w800)),
                                    ),
                                    const SizedBox(width: 5),
                                    const SLVerifiedIcon(),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded, size: 15, color: SL.amber),
                                    const SizedBox(width: 4),
                                    Text('${gig.workerRating}',
                                        style: SL.manrope(13, weight: FontWeight.w800, color: SL.ink)),
                                    const SizedBox(width: 4),
                                    Text('(${gig.reviewCount} reviews)',
                                        style: SL.manrope(12, color: SL.muted)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(gig.workerBio, style: SL.manrope(12.5, color: SL.body, height: 1.45)),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          final bookingCtl = context.read<BookingController>();
                          bookingCtl.startFor(Pro(
                            name: gig.workerName,
                            initials: gig.workerAvatar,
                            gradient: SL.avatarTeal,
                            trade: gig.category,
                            rating: gig.workerRating.toString(),
                            reviews: '${gig.reviewCount} reviews',
                            distance: '2.5 mi',
                            response: gig.turnaround,
                            price: gig.price,
                            bio: gig.workerBio,
                          ));
                          Navigator.pushNamed(context, Routes.proProfile);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SL.teal.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.person_rounded, size: 16, color: SL.teal),
                              const SizedBox(width: 6),
                              Text('View Full Worker Profile',
                                  style: SL.sora(12.5, weight: FontWeight.w700, color: SL.teal)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.paddingOf(context).bottom + 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4)),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Pay in cash to pro', style: SL.manrope(11, color: SL.muted)),
                      Text(gig.price, style: SL.sora(18, weight: FontWeight.w800, color: SL.teal)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    final bookingCtl = context.read<BookingController>();
                    bookingCtl.startFor(Pro(
                      name: gig.workerName,
                      initials: gig.workerAvatar,
                      gradient: SL.avatarTeal,
                      trade: gig.category,
                      rating: gig.workerRating.toString(),
                      reviews: '${gig.reviewCount} reviews',
                      distance: '2.5 mi',
                      response: gig.turnaround,
                      price: gig.price,
                      bio: gig.workerBio,
                    ));
                    bookingCtl.update((d) { d.issueType = gig.title; });
                    Navigator.pushNamed(context, Routes.bookingTime);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                    decoration: BoxDecoration(
                      color: SL.teal,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 16, color: Colors.white),
                        const SizedBox(width: 8),
                        Text('Book This Service', style: SL.sora(13.5, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
