import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/gig_photo_card.dart';
import '../../widgets/motion.dart';
import '../../widgets/nav_bars.dart';
import '../../widgets/sl_location_card.dart';
import '../../widgets/sl_text_field.dart';

/// Compact worker-rating string for a gig. The gig-list endpoint sends no
/// rating, so this is '0.0' whenever [ServiceGig.workerRating] is 0 — callers
/// must render a neutral state at 0 rather than showing "0.0".
String _gigRatingStr(ServiceGig g) =>
    g.workerRating > 0 ? g.workerRating.toStringAsFixed(1) : '0.0';

/// 02 — Explore / Search Results. The search box, service chips and sort chips
/// all filter/reorder the live pro list; Book seeds the booking draft.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _subFilters = [
    'All',
    'Leak Repair',
    'Drain Cleaning',
    'Water Heater',
    'Emergency',
  ];
  static const List<IconData> _subFilterIcons = [
    Icons.grid_view_rounded,
    Icons.water_drop_rounded,
    Icons.plumbing_rounded,
    Icons.local_fire_department_rounded,
    Icons.bolt_rounded,
  ];

  // Filter-sheet price range bounds (matches the design's $0–$500 slider).
  static const double _priceFloor = 0;
  static const double _priceCeil = 500;

  final _search = TextEditingController();
  int _subFilter = 0;
  String? _categoryFilter;
  double? _maxDistance;
  RangeValues _priceRange = const RangeValues(_priceFloor, _priceCeil);
  bool _availableToday = false;

  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GigController>().loadBrowseGigs();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['category'] is String) {
        _categoryFilter = args['category'] as String;
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ServiceGig> get _gigsResults {
    final gigCtrl = context.watch<GigController>();
    var list = gigCtrl.browseGigs.toList();
    list = list.where((g) => g.isActive).toList();
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (g) =>
                g.title.toLowerCase().contains(q) ||
                g.category.toLowerCase().contains(q) ||
                g.description.toLowerCase().contains(q) ||
                g.workerName.toLowerCase().contains(q),
          )
          .toList();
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

    if (_priceRange.start > _priceFloor || _priceRange.end < _priceCeil) {
      list = list
          .where(
            (g) =>
                _num(g.price) >= _priceRange.start &&
                _num(g.price) <= _priceRange.end,
          )
          .toList();
    }

    if (_availableToday) {
      list = list.where((g) {
        final t = g.turnaround.toLowerCase();
        return t.contains('hr') || t.contains('today') || t.contains('asap');
      }).toList();
    }

    return list;
  }

  static double _num(String s) =>
      double.tryParse(RegExp(r'[\d.]+').firstMatch(s)?.group(0) ?? '') ?? 0;

  Widget _gigsSkeletons() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
      children: const [
        SLGigCardSkeleton(),
        SizedBox(height: 14),
        SLGigCardSkeleton(),
        SizedBox(height: 14),
        SLGigCardSkeleton(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Stack(
          children: [
            Column(
              children: [
                _header(context),
                Expanded(
                  child:
                      context.watch<GigController>().isLoading &&
                          !context.watch<GigController>().hasLoadedBrowseGigs
                      ? _gigsSkeletons()
                      : (_gigsResults.isEmpty
                            ? _empty()
                            : RefreshIndicator(
                                color: SL.teal,
                                onRefresh: () => context
                                    .read<GigController>()
                                    .loadBrowseGigs(),
                                child: ListView(
                                  padding: const EdgeInsets.fromLTRB(
                                    22,
                                    10,
                                    22,
                                    110,
                                  ),
                                  children: [
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text:
                                                '${_gigsResults.length} service gig${_gigsResults.length == 1 ? '' : 's'}',
                                            style: SL.manrope(
                                              12.5,
                                              weight: FontWeight.w800,
                                              color: SL.ink,
                                            ),
                                          ),
                                          const TextSpan(
                                            text: ' available near you',
                                          ),
                                        ],
                                      ),
                                      style: SL.manrope(12.5, color: SL.muted),
                                    ),
                                    const SizedBox(height: 10),
                                    for (
                                      var i = 0;
                                      i < _gigsResults.length;
                                      i++
                                    ) ...[
                                      _GigCard(
                                        gig: _gigsResults[i],
                                        onTapDetail: () => showGigDetailSheet(
                                          context,
                                          _gigsResults[i],
                                        ),
                                        animationIndex: i,
                                      ),
                                      const SizedBox(height: 14),
                                    ],
                                  ],
                                ),
                              )),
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
          Text(
            'No pros match your filters',
            style: SL.manrope(14, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Try a different name, service or trade',
            style: SL.manrope(12.5, color: SL.hint),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final hasActiveFilters =
        (_categoryFilter != null ||
        _maxDistance != null ||
        _priceRange.start > _priceFloor ||
        _priceRange.end < _priceCeil ||
        _availableToday);

    return Container(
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
            padding: EdgeInsets.fromLTRB(
              22,
              MediaQuery.paddingOf(context).top + 12,
              0,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 22),
                  child: GestureDetector(
                    onTap: () => showLocationModalSheet(
                      context,
                      initialLocation: 'San Francisco, CA',
                      onSelected: (_) {},
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: Color(0xFFB9C9CD),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'San Francisco, CA',
                          style: SL.manrope(
                            12,
                            weight: FontWeight.w700,
                            color: const Color(0xFFB9C9CD),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 22),
                  child: Text(
                    'Find trusted local pros',
                    style: SL.sora(
                      24,
                      weight: FontWeight.w800,
                      color: Colors.white,
                      spacing: -.4,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(right: 22),
                  child: Row(
                    children: [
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
                                color: hasActiveFilters
                                    ? Colors.white
                                    : SL.coral.withValues(alpha: .22),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: hasActiveFilters
                                      ? Colors.white
                                      : SL.coral.withValues(alpha: .5),
                                  width: 1.4,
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
                                color: hasActiveFilters
                                    ? SL.teal
                                    : SL.coralLight,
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
                                    border: Border.all(
                                      color: SL.teal,
                                      width: 1.5,
                                    ),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white
                                : Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: selected
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: .12),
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
                                style: SL.sora(
                                  12,
                                  weight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected ? SL.teal : Colors.white,
                                ),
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
          ),
        ),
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
      'Tutoring',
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
            if (_priceRange.start > _priceFloor ||
                _priceRange.end < _priceCeil) {
              c++;
            }
            if (_availableToday) c++;
            return c;
          }

          final activeCount = countActive();

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
            ),
            padding: EdgeInsets.fromLTRB(
              22,
              16,
              22,
              MediaQuery.paddingOf(ctx).bottom + 20,
            ),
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
                    const Spacer(),
                    if (activeCount > 0)
                      SLBadge(
                        '$activeCount Active',
                        color: SL.teal,
                        icon: Icons.tune_rounded,
                        fontSize: 11.5,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Service Category',
                          style: SL.sora(
                            13,
                            weight: FontWeight.w800,
                            color: SL.navy,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: categories.length,
                            separatorBuilder: (_, index) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final cat = categories[i];
                              final selected =
                                  (_categoryFilter == null && i == 0) ||
                                  _categoryFilter == cat;
                              final icon =
                                  categoryIcons[cat] ?? Icons.category_rounded;
                              return GestureDetector(
                                onTap: () {
                                  setState(
                                    () =>
                                        _categoryFilter = (i == 0 ? null : cat),
                                  );
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFE0F2F1)
                                        : SL.bg,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: selected ? SL.teal : SL.border,
                                      width: selected ? 1.6 : 1,
                                    ),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x180097A7),
                                              blurRadius: 6,
                                              offset: Offset(0, 2),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        icon,
                                        size: 14,
                                        color: selected ? SL.teal : SL.muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        cat,
                                        style: SL.manrope(
                                          12,
                                          weight: selected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: selected ? SL.navy : SL.label,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Distance Radius',
                          style: SL.sora(
                            13,
                            weight: FontWeight.w800,
                            color: SL.navy,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: 5,
                            separatorBuilder: (_, index) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final vals = [null, 1.0, 5.0, 10.0, 25.0];
                              final val = vals[i];
                              final selected = _maxDistance == val;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _maxDistance = val);
                                  setSheetState(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFE0F2F1)
                                        : SL.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selected ? SL.teal : SL.border,
                                      width: selected ? 1.6 : 1,
                                    ),
                                    boxShadow: selected
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x180097A7),
                                              blurRadius: 6,
                                              offset: Offset(0, 2),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Text(
                                    val == null
                                        ? 'Any distance'
                                        : '<${val.toInt()} mi',
                                    style: SL.manrope(
                                      12,
                                      weight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: selected ? SL.navy : SL.label,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Text(
                              'Price range',
                              style: SL.sora(
                                13,
                                weight: FontWeight.w800,
                                color: SL.navy,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '\$${_priceRange.start.round()} - \$${_priceRange.end.round()}',
                              style: SL.manrope(
                                12.5,
                                weight: FontWeight.w800,
                                color: SL.teal,
                              ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: SL.teal,
                            inactiveTrackColor: SL.border,
                            thumbColor: SL.teal,
                            overlayColor: SL.teal.withValues(alpha: .12),
                            rangeThumbShape: const RoundRangeSliderThumbShape(
                              enabledThumbRadius: 9,
                            ),
                            trackHeight: 4,
                          ),
                          child: RangeSlider(
                            values: _priceRange,
                            min: _priceFloor,
                            max: _priceCeil,
                            divisions: 50,
                            onChanged: (values) {
                              setState(() => _priceRange = values);
                              setSheetState(() {});
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Availability',
                                    style: SL.sora(
                                      13,
                                      weight: FontWeight.w800,
                                      color: SL.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Only show pros available today',
                                    style: SL.manrope(11.5, color: SL.hint),
                                  ),
                                ],
                              ),
                            ),
                            SLSwitch(
                              value: _availableToday,
                              onChanged: (v) {
                                setState(() => _availableToday = v);
                                setSheetState(() {});
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: SLOutlineButton(
                        'Reset',
                        onTap: activeCount == 0
                            ? null
                            : () {
                                setState(() {
                                  _categoryFilter = null;
                                  _maxDistance = null;
                                  _priceRange = const RangeValues(
                                    _priceFloor,
                                    _priceCeil,
                                  );
                                  _availableToday = false;
                                });
                                setSheetState(() {});
                              },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SLPrimaryButton(
                        _gigsResults.isEmpty
                            ? 'No Results'
                            : 'Show ${_gigsResults.length} Result${_gigsResults.length == 1 ? '' : 's'}',
                        onTap: _gigsResults.isEmpty
                            ? null
                            : () => Navigator.pop(ctx),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GigCard extends StatelessWidget {
  const _GigCard({
    required this.gig,
    required this.onTapDetail,
    this.animationIndex = 0,
  });
  final ServiceGig gig;
  final VoidCallback onTapDetail;
  final int animationIndex;

  Pro get _pro => Pro(
    id: gig.workerId,
    name: gig.workerName,
    initials: gig.workerAvatar,
    gradient: SL.avatarTeal,
    trade: gig.category,
    rating: _gigRatingStr(gig),
    reviews: '${gig.reviewCount} reviews',
    distance: '2.5 mi',
    response: gig.turnaround,
    price: gig.price,
    bio: gig.workerBio,
  );

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final pro = _pro;
    final isFavourite = catalog.isFavourite(pro);

    return SLGigPhotoCard(
      animationIndex: animationIndex,
      categoryLabel: gig.category,
      title: gig.title,
      descriptionText: gig.description,
      onTitleTap: onTapDetail,
      photoUrl: gig.photoUrls.isNotEmpty ? gig.photoUrls.first : null,
      trailingPhotoControl: GestureDetector(
        onTap: () async {
          HapticFeedback.lightImpact();
          final catalog = context.read<CatalogController>();
          await catalog.toggleFavourite(pro);
          if (!context.mounted) return;
          if (catalog.favouritesError != null) {
            slSnack(
              context,
              catalog.favouritesError!,
              icon: Icons.error_outline,
            );
          }
        },
        child:
            Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .92),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isFavourite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 16,
                    color: isFavourite ? SL.heart : SL.hint,
                  ),
                )
                .animate(target: isFavourite ? 1 : 0)
                .scaleXY(
                  begin: 1,
                  end: 1.25,
                  duration: slMotion(context, 350.ms),
                  curve: Curves.elasticOut,
                ),
      ),
      infoRow: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF7FAFA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2EBED)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Stack(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: SL.avatarTeal,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    gig.workerAvatar,
                    style: SL.sora(
                      15.5,
                      weight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: SL.greenBright,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          gig.workerName,
                          style: SL.sora(13, weight: FontWeight.w800, color: SL.ink),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const SLVerifiedIcon(),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (gig.reviewCount == 0)
                        Text(
                          'New',
                          style: SL.manrope(
                            11.5,
                            weight: FontWeight.w700,
                            color: SL.muted,
                          ),
                        )
                      else ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: SL.amber,
                        ),
                        const SizedBox(width: 2.5),
                        Text(
                          gig.workerRating.toStringAsFixed(1),
                          style: SL.manrope(
                            11.5,
                            weight: FontWeight.w800,
                            color: SL.ink,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '(${gig.reviewCount})',
                          style: SL.manrope(
                            10.5,
                            weight: FontWeight.w600,
                            color: SL.muted,
                          ),
                        ),
                      ],
                      const SizedBox(width: 5),
                      Text(
                        '· ${gig.turnaround}',
                        style: SL.manrope(
                          11,
                          weight: FontWeight.w600,
                          color: SL.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE8F7F7), Color(0xFFDCF2F2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF80CBC4), width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0C0097A7),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    gig.price,
                    style: SL.sora(
                      17,
                      weight: FontWeight.w800,
                      color: SL.tealDeep,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.payments_outlined,
                        size: 10,
                        color: SL.tealDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        gig.priceType.isEmpty ? 'direct cash' : gig.priceType.toLowerCase(),
                        style: SL.manrope(
                          9.5,
                          weight: FontWeight.w800,
                          color: SL.tealDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      footer: Row(
        children: [
          Expanded(
            flex: 5,
            child: GestureDetector(
              onTap: () {
                final bookingCtl = context.read<BookingController>();
                bookingCtl.startFor(pro);
                bookingCtl.update((d) {
                  d.issueType = '';
                  d.description = '';
                  final priceVal = double.tryParse(
                    gig.price.replaceAll(RegExp(r'[^\d.]'), ''),
                  );
                  if (priceVal != null && priceVal > 0) {
                    d.visitFee = priceVal;
                    d.repairEst = 0;
                  }
                });
                Navigator.pushNamed(context, Routes.bookingTime);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10.5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SL.teal,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x220097A7),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 13.5,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Book Now',
                      style: SL.sora(12.5, weight: FontWeight.w700, color: Colors.white),
                    ),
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
                padding: const EdgeInsets.symmetric(vertical: 10.5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: SL.border, width: 1.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'View Details',
                  style: SL.sora(12.5, weight: FontWeight.w700, color: SL.ink),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, Routes.messages),
            child: Container(
              padding: const EdgeInsets.all(10.5),
              decoration: BoxDecoration(
                color: const Color(0xFFF4FAFA),
                border: Border.all(color: const Color(0xFFB2DFDB), width: 1.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 18,
                color: SL.teal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showGigDetailSheet(BuildContext context, ServiceGig gig) {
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.build_circle_outlined,
                            size: 14,
                            color: SL.tealDeep,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            gig.category,
                            style: SL.manrope(
                              12,
                              weight: FontWeight.w800,
                              color: SL.tealDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SL.teal,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        gig.price,
                        style: SL.sora(
                          16,
                          weight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: gig.photos.isEmpty
                      ? const SLPhotoPlaceholder(height: 160, radius: 16)
                      : Image.memory(
                          gig.photos.first,
                          height: 160,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                ),
                const SizedBox(height: 14),
                Text(
                  gig.title,
                  style: SL.sora(18, weight: FontWeight.w800, color: SL.ink),
                ),
                const SizedBox(height: 10),
                Text(
                  gig.description,
                  style: SL.manrope(13.5, color: SL.body, height: 1.55),
                ),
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
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: SL.teal,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item,
                                  style: SL.manrope(
                                    13,
                                    weight: FontWeight.w700,
                                    color: SL.ink,
                                  ),
                                ),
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
                                child: Text(
                                  gig.workerAvatar,
                                  style: SL.sora(
                                    16,
                                    weight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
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
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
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
                                      child: Text(
                                        gig.workerName,
                                        style: SL.manrope(
                                          15,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    const SLVerifiedIcon(),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    if (gig.reviewCount == 0)
                                      Text(
                                        'New',
                                        style: SL.manrope(
                                          13,
                                          weight: FontWeight.w700,
                                          color: SL.muted,
                                        ),
                                      )
                                    else ...[
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 15,
                                        color: SL.amber,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        gig.workerRating.toStringAsFixed(1),
                                        style: SL.manrope(
                                          13,
                                          weight: FontWeight.w800,
                                          color: SL.ink,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '(${gig.reviewCount} reviews)',
                                        style: SL.manrope(12, color: SL.muted),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        gig.workerBio,
                        style: SL.manrope(12.5, color: SL.body, height: 1.45),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          context.read<CatalogController>().view(
                            Pro(
                              name: gig.workerName,
                              initials: gig.workerAvatar,
                              gradient: SL.avatarTeal,
                              trade: gig.category,
                              rating: _gigRatingStr(gig),
                              reviews: '${gig.reviewCount} reviews',
                              distance: '2.5 mi',
                              response: gig.turnaround,
                              price: gig.price,
                              bio: gig.workerBio,
                            ),
                          );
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
                              const Icon(
                                Icons.person_rounded,
                                size: 16,
                                color: SL.teal,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'View Full Worker Profile',
                                style: SL.sora(
                                  12.5,
                                  weight: FontWeight.w700,
                                  color: SL.teal,
                                ),
                              ),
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
            padding: EdgeInsets.fromLTRB(
              22,
              14,
              22,
              MediaQuery.paddingOf(context).bottom + 14,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 16,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Pay in cash to pro',
                        style: SL.manrope(11, color: SL.muted),
                      ),
                      Text(
                        gig.price,
                        style: SL.sora(
                          18,
                          weight: FontWeight.w800,
                          color: SL.teal,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    final bookingCtl = context.read<BookingController>();
                    bookingCtl.startFor(
                      Pro(
                        id: gig.workerId,
                        name: gig.workerName,
                        initials: gig.workerAvatar,
                        gradient: SL.avatarTeal,
                        trade: gig.category,
                        rating: _gigRatingStr(gig),
                        reviews: '${gig.reviewCount} reviews',
                        distance: '2.5 mi',
                        response: gig.turnaround,
                        price: gig.price,
                        bio: gig.workerBio,
                      ),
                    );
                    bookingCtl.update((d) {
                      d.issueType = '';
                      d.description = '';
                      final priceVal = double.tryParse(
                        gig.price.replaceAll(RegExp(r'[^\d.]'), ''),
                      );
                      if (priceVal != null && priceVal > 0) {
                        d.visitFee = priceVal;
                        d.repairEst = 0;
                      }
                    });
                    Navigator.pushNamed(context, Routes.bookingTime);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: SL.teal,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Book This Service',
                          style: SL.sora(13.5, color: Colors.white),
                        ),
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
