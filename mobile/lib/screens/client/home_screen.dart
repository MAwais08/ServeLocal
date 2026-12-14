import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';
import '../../widgets/sl_location_card.dart';

/// 01 — Home.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CatalogController>()
        ..loadCategories()
        ..searchWorkers();
      context.read<BookingController>().loadBookings();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 24),
                      child: _header(context),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 22,
                      right: 22,
                      child: _searchBar(context),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _upNext(context),
                      SLSectionHeader('Services',
                          actionLabel: 'See all',
                          onAction: () => Navigator.pushNamed(context, Routes.categories)),
                      const SizedBox(height: 12),
                      _categoryGrid(context),
                      const SizedBox(height: 18),
                      _postJobCard(context),
                      const SizedBox(height: 22),
                      SLSectionHeader('Top rated near you',
                          actionLabel: 'See all',
                          onAction: () => Navigator.pushNamed(context, Routes.explore)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _topRatedCarousel(context),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ..._popularNearYou(context),
                      const SizedBox(height: 22),
                      _zeroCommissionCard(context),
                    ],
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.home),
            ),
          ],
        ),
      ),
    );
  }

  /// The client's next booking, so a returning user lands on what is happening, not a catalogue.
  Widget _upNext(BuildContext context) {
    final upcoming = context
        .watch<BookingController>()
        .upcomingBookings
        .where((b) => b.scheduledAt != null && b.scheduledAt!.isAfter(DateTime.now().subtract(const Duration(hours: 3))))
        .toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    if (upcoming.isEmpty) return const SizedBox.shrink();
    final b = upcoming.first;
    final waiting = b.status == BookingStatus.pending;
    final proposed = b.status == BookingStatus.proposed;
    final label = proposed ? 'New time proposed' : waiting ? 'Waiting for ${b.pro.name.split(' ').first}' : 'Up next';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: SLCard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.pushNamed(context, Routes.myBookings),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: (proposed ? SL.amber : SL.teal).withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(proposed ? Icons.update_rounded : Icons.event_available_rounded,
                  size: 22, color: proposed ? SL.amber : SL.tealDeep),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: SL.manrope(11.5,
                          weight: FontWeight.w800, color: proposed ? SL.amber : SL.tealDeep)),
                  const SizedBox(height: 2),
                  Text(b.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(14, weight: FontWeight.w800)),
                  Text('${b.dateLabel} · ${b.timeLabel}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(12, color: SL.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 22, color: SL.hint),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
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
            // The search card overlaps the header's bottom edge and grows with text size, so grow the padding too.
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 16, 22,
                36 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 48),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(builder: (context) {
                        final session = Provider.of<SessionState?>(context);
                        final addressCtrl = Provider.of<AddressController?>(context);
                        final addresses = addressCtrl?.addresses ?? const <SavedAddress>[];
                        final defaultAddr = addresses.where((a) => a.isDefault).firstOrNull?.line
                            ?? (addresses.isNotEmpty ? addresses.first.line : null);
                        final userLoc = session?.user?.location;
                        final currentLoc = (userLoc != null && userLoc.isNotEmpty)
                            ? userLoc
                            : (defaultAddr ?? 'Set your location');
                        return GestureDetector(
                          onTap: () {
                            showLocationModalSheet(
                              context,
                              initialLocation: currentLoc,
                              onSelected: (loc) {
                                final s = Provider.of<SessionState?>(context, listen: false);
                              s?.updateLocation(loc);
                              },
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on_outlined, size: 14, color: Colors.white),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  currentLoc,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SL.manrope(12.5, color: Colors.white.withValues(alpha: .9), weight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.white70),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      Text('Hi ${context.watch<SessionState>().greetingName},\nwhat needs fixing?',
                          style: SL.sora(21, color: Colors.white, spacing: -.4, height: 1.25)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.notifications),
                  child: Stack(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .14),
                        ),
                        child: const Icon(Icons.notifications_none_rounded, size: 20, color: Colors.white),
                      ),
                      if (context.watch<NotificationController>().unreadCount > 0)
                        Positioned(
                          top: 9,
                          right: 11,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: SL.yellow,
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
        ),
      ),
    );
  }

  Widget _searchBar(BuildContext context) {
    return SLCard(
      radius: 15,
      shadow: SL.floatShadow,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      onTap: () => Navigator.pushNamed(context, Routes.explore),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: SL.teal),
          const SizedBox(width: 10),
          Expanded(
            // One line: a wrapped hint makes the card taller and it then covers the greeting above.
            child: Text('Search plumbers, electricians…',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(14, color: SL.hint)),
          ),
          Container(width: 1, height: 18, color: const Color(0xFFE5EAED)),
          const SizedBox(width: 12),
          const Icon(Icons.tune_rounded, size: 17, color: SL.ink),
        ],
      ),
    );
  }

  Widget _categoryGrid(BuildContext context) {
    final cats = context
        .watch<CatalogController>()
        .categoryGroups
        .expand((g) => g.categories)
        .take(8)
        .toList();
    if (cats.isEmpty) {
      // Not loaded yet (or the load failed): show nothing rather than
      // inventing category names. The post-frame loadCategories() fills this
      // in as soon as the API responds.
      return const SizedBox.shrink();
    }
    return GridView.count(
      // Without this a scroll view adds the status-bar height as top padding, leaving a gap under the header.
      padding: EdgeInsets.zero,
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: .92,
      children: [
        for (final cat in cats)
          GestureDetector(
            onTap: () => Navigator.pushNamed(
              context,
              Routes.explore,
              arguments: {'categoryId': (cat.id ?? cat.label), 'category': cat.label},
            ),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: SL.cardShadow,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(cat.icon, size: 22, color: SL.teal),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    // Shrink to fit so large text never cuts a service name to "Plumbi…".
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        cat.label,
                        maxLines: 1,
                        style: SL.manrope(11, weight: FontWeight.w700, color: SL.label),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// Recruiting banner for pros: quiet and last, so it never competes with hiring.
  Widget _zeroCommissionCard(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, Routes.workerLanding),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: SL.navy, borderRadius: BorderRadius.circular(SL.rCardLg)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Are you a pro?', style: SL.sora(15, color: Colors.white)),
                  const SizedBox(height: 3),
                  Text('Zero commission. Keep 100% for a flat \$5/mo.',
                      style: SL.manrope(12, color: Colors.white.withValues(alpha: .72), height: 1.45)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(99)),
              child: Text('Join', style: SL.manrope(12.5, weight: FontWeight.w800, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  /// The main action on this screen: one hero card, with "ASAP" folded in instead of a second card.
  Widget _postJobCard(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, Routes.postJob),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [SL.teal, SL.tealDeep],
          ),
          borderRadius: BorderRadius.circular(SL.rCardLg),
          boxShadow: const [
            BoxShadow(color: Color(0x330097A7), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -6),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Not sure who to hire?', style: SL.sora(16.5, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('Post a job and verified pros send you offers. Need it today? Mark it ASAP.',
                      style: SL.manrope(12.5, color: Colors.white.withValues(alpha: .85), height: 1.45)),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Post a job', style: SL.manrope(13, weight: FontWeight.w800, color: SL.tealDeep)),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 15, color: SL.tealDeep),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), shape: BoxShape.circle),
              child: const Icon(Icons.post_add_rounded, size: 28, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topRatedCarousel(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final pros = catalog.searchResults.take(5).toList();

    if (pros.isEmpty) {
      // No fabricated pros: either the search feed is still loading, or there
      // genuinely are no listed pros nearby yet.
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Text(
          catalog.isSearching
              ? 'Finding pros near you…'
              : 'No pros listed near you yet.',
          style: SL.manrope(12.5, color: SL.hint),
        ),
      );
    }

    return SizedBox(
      height: 192,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        itemCount: pros.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final pro = pros[i];
          final n = int.tryParse(pro.reviews.split(' ').first) ?? 0;
          return GestureDetector(
            onTap: () {
              context.read<CatalogController>().view(pro);
              Navigator.pushNamed(context, Routes.proProfile);
            },
            child: Container(
              width: 172,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(SL.rCardLg),
                boxShadow: SL.cardShadowLg,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      Container(
                        height: 96,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: pro.gradient,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          pro.initials,
                          style: SL.sora(28, weight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .92),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: n == 0
                              ? Text('New',
                                  style: SL.manrope(10,
                                      weight: FontWeight.w700, color: SL.muted))
                              : Row(
                                  children: [
                                    const Icon(Icons.star_rounded,
                                        size: 11, color: SL.gold),
                                    const SizedBox(width: 3),
                                    Text(pro.rating,
                                        style: SL.manrope(10,
                                            weight: FontWeight.w700)),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pro.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(13.5, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('${pro.trade} · ${pro.distance}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(11.5, color: SL.muted)),
                          const SizedBox(height: 6),
                          Text(pro.priceText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// "Popular near you" — up to two live workers from the search feed. There
  /// is no backend "most booked" metric, so there are no booking-count badges;
  /// each row is a plain nav row. Renders nothing when the search feed is
  /// empty.
  List<Widget> _popularNearYou(BuildContext context) {
    // The first five already sit in "Top rated"; only list the rest so nobody appears twice.
    final pros = context.watch<CatalogController>().searchResults.skip(5).take(3).toList();
    if (pros.isEmpty) return const [];
    return [
      const SizedBox(height: 22),
      const SLSectionHeader('Popular near you'),
      const SizedBox(height: 12),
      for (var i = 0; i < pros.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        _mostBookedRow(context, pros[i]),
      ],
    ];
  }

  Widget _mostBookedRow(BuildContext context, Pro pro) {
    return SLCard(
      padding: const EdgeInsets.all(13),
      onTap: () {
        context.read<CatalogController>().view(pro);
        Navigator.pushNamed(context, Routes.proProfile);
      },
      child: Row(
        children: [
          SLAvatar(pro.initials, gradient: pro.gradient, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                Text(pro.trade, style: SL.manrope(12, color: SL.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 20, color: SL.faint),
        ],
      ),
    );
  }
}
