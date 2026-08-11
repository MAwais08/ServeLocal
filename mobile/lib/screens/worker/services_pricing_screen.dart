import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/gig_photo_card.dart';
import '../../widgets/motion.dart';
import '../../widgets/nav_bars.dart';

enum WorkerGigsTab { listedGigs, bookingRequests }
enum BookingFilterStatus { all, pending, confirmed, completed, cancelled }

/// W — Worker · Services & Pricing (My Gigs Tab).
/// High-converting Fiverr-seller style Gig Management Hub matching Client Explore layout.
class ServicesPricingScreen extends StatefulWidget {
  const ServicesPricingScreen({super.key});

  @override
  State<ServicesPricingScreen> createState() => _ServicesPricingScreenState();
}

class _ServicesPricingScreenState extends State<ServicesPricingScreen> {
  WorkerGigsTab _currentTab = WorkerGigsTab.listedGigs;
  BookingFilterStatus _selectedBookingFilter = BookingFilterStatus.all;
  String? _filteredGigTitle;

  final List<ServiceGig> _myGigs = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GigController>().loadMyGigs();
        context.read<BookingController>().loadBookings();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final gigCtrl = context.watch<GigController>();
    final bookingCtl = context.watch<BookingController>();
    final myGigs = gigCtrl.myGigs;
    final activeCount = myGigs.where((g) => g.isActive).length;

    final allBookings = bookingCtl.bookings;
    final pendingCount = allBookings.where((b) => b.status == BookingStatus.pending).length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                // Top Header matching Client Explore layout (Pill switch inside header + Create Gig action bar)
                _buildHeader(context, pendingCount),

                // Main Tab Content
                Expanded(
                  child: _currentTab == WorkerGigsTab.listedGigs
                      ? _buildListedGigsTab(myGigs, activeCount, allBookings)
                      : _buildBookingRequestsTab(allBookings),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.gigs),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER WITH TOGGLE SWITCH INSIDE HEADER + CREATE GIG BAR (MATCHING CLIENT EXPLORE!) ---
  Widget _buildHeader(BuildContext context, int pendingCount) {
    return Container(
      decoration: const BoxDecoration(
        gradient: SL.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(
            children: [
              // Row 1: Title & Segmented Toggle Switch inside header (Matching Client Explore)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('My Service Gigs',
                            style: SL.sora(20, weight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('Manage gigs & client bookings',
                            style: SL.manrope(12, color: Colors.white.withValues(alpha: .85))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Segmented Toggle Switch inside Header
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: .25)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _headerTabButton(
                        title: 'My Listed Gigs',
                        isSelected: _currentTab == WorkerGigsTab.listedGigs,
                        onTap: () => setState(() {
                          _currentTab = WorkerGigsTab.listedGigs;
                          _filteredGigTitle = null;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _headerTabButton(
                        title: 'Client Bookings',
                        isSelected: _currentTab == WorkerGigsTab.bookingRequests,
                        badge: pendingCount > 0 ? '$pendingCount' : null,
                        pulseBadge: pendingCount > 0,
                        onTap: () => setState(() => _currentTab = WorkerGigsTab.bookingRequests),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Row 2: "+ Create New Service Gig" Action Bar (Positioned where search bar is on Client Explore!)
              GestureDetector(
                onTap: () async {
                  final newGig = await Navigator.pushNamed(context, Routes.createGig);
                  if (newGig is ServiceGig) {
                    setState(() => _myGigs.insert(0, newGig));
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.add_circle_rounded, size: 20, color: SL.tealDeep),
                      const SizedBox(width: 10),
                      Text('+ Create New Service Gig',
                          style: SL.sora(13.5, weight: FontWeight.w800, color: SL.tealDeep)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: SL.teal.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text('Publish', style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerTabButton({
    required String title,
    required bool isSelected,
    String? badge,
    bool isBadgeMint = false,
    bool pulseBadge = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: isSelected
              ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: SL.sora(12.5,
                  weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? SL.ink : Colors.white),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Builder(builder: (context) {
                final chip = Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isBadgeMint ? const Color(0xFFE0F2F1) : SL.bgSubtle)
                        : Colors.white.withValues(alpha: .25),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge,
                    style: SL.manrope(10.5,
                        weight: FontWeight.w800,
                        color: isSelected ? (isBadgeMint ? SL.tealDeep : SL.body) : Colors.white),
                  ),
                );
                if (!pulseBadge) return chip;
                return chip
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scaleXY(begin: 1, end: 1.15, duration: slMotion(context, 700.ms));
              }),
            ],
          ],
        ),
      ),
    );
  }

  // --- TAB 1: LISTED GIGS TAB ---
  Widget _buildListedGigsTab(List<ServiceGig> myGigs, int activeCount, List<Booking> allBookings) {
    final gigCtrl = context.watch<GigController>();
    if (gigCtrl.isLoading || (!gigCtrl.hasLoadedMyGigs && myGigs.isEmpty)) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
        children: const [
          SLSkeletonCard(),
          SizedBox(height: 12),
          SLSkeletonCard(),
        ],
      );
    }

    final totalViews = myGigs.fold(0, (sum, g) => sum + g.viewsCount);
    final totalBookings = myGigs.fold(0, (sum, g) => sum + g.bookingsCount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
      children: [
        // Performance Dashboard Metrics
        _buildSellerPerformanceCard(activeCount, totalViews, totalBookings),
        const SizedBox(height: 18),

        // Listed Service Gigs Section Header
        Row(
          children: [
            const Expanded(child: SLSectionLabel('Your Listed Service Gigs')),
            Text('${myGigs.length} gigs active', style: SL.manrope(12, color: SL.muted)),
          ],
        ),
        const SizedBox(height: 12),

        if (myGigs.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Icon(Icons.inventory_2_outlined, size: 38, color: SL.muted),
                const SizedBox(height: 10),
                Text('No service gigs listed yet', style: SL.sora(14, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Tap "+ Create New Service Gig" above to publish your first service gig.',
                    style: SL.manrope(12.5, color: SL.muted), textAlign: TextAlign.center),
              ],
            ),
          )
        else
          for (int i = 0; i < myGigs.length; i++) ...[
            _buildWorkerGigCard(myGigs[i], i, allBookings),
            const SizedBox(height: 16),
          ],
      ],
    );
  }

  // --- PERFORMANCE CARD ---
  Widget _buildSellerPerformanceCard(int activeCount, int totalViews, int totalBookings) {
    return SLCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      shadow: SL.cardShadowLg,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: SL.teal.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_rounded, size: 14, color: SL.tealDeep),
                    const SizedBox(width: 5),
                    Text('Pro Seller Dashboard',
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
                  ],
                ),
              ),
              const Spacer(),
              SLBadge('$activeCount active gigs'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _metricStatTile(
                  icon: Icons.remove_red_eye_outlined,
                  label: 'Impressions',
                  value: '$totalViews',
                ),
              ),
              Container(width: 1, height: 28, color: SL.divider),
              Expanded(
                child: _metricStatTile(
                  icon: Icons.calendar_month_outlined,
                  label: 'Bookings',
                  value: '$totalBookings',
                ),
              ),
              Container(width: 1, height: 28, color: SL.divider),
              Expanded(
                child: _metricStatTile(
                  icon: Icons.star_rounded,
                  label: 'Rating',
                  value: '${MockData.getWorkerRatingFormatted(Provider.of<SessionState?>(context)?.user?.name ?? 'Ali')} ★',
                  iconColor: SL.amber,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkerGigCard(ServiceGig gig, int index, List<Booking> allBookings) {
    final gigBookingsCount = allBookings
        .where((b) =>
            b.service.toLowerCase().contains(gig.category.toLowerCase()) ||
            b.service.toLowerCase().contains(gig.title.toLowerCase()) ||
            b.description.toLowerCase().contains(gig.category.toLowerCase()) ||
            b.description.toLowerCase().contains(gig.title.toLowerCase()) ||
            allBookings.length == 1)
        .length;

    return SLGigPhotoCard(
      animationIndex: index,
      categoryLabel: gig.category,
      title: gig.title,
      descriptionText: gig.description,
      photoUrl: gig.photoUrls.isNotEmpty ? gig.photoUrls.first : null,
      onTitleTap: () async {
        final deleted = await Navigator.pushNamed(context, Routes.workerGigDetail, arguments: gig);
        if (deleted == true) {
          setState(() => _myGigs.removeAt(index));
        } else {
          setState(() {});
        }
      },
      trailingPhotoControl: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92), borderRadius: BorderRadius.circular(99)),
        child: Transform.scale(
          scale: 0.85,
          child: Switch.adaptive(
            value: gig.isActive,
            activeThumbColor: SL.teal,
            onChanged: (val) async {
              HapticFeedback.lightImpact();
              setState(() => gig.isActive = val);
              if (gig.id.isNotEmpty) {
                try {
                  await context.read<GigController>().setGigActive(gig, val);
                } catch (_) {}
              }
              if (mounted) slSnack(context, gig.isActive ? 'Gig activated' : 'Gig paused');
            },
          ),
        ),
      ),
      infoRow: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: gig.price, style: SL.sora(16.5, weight: FontWeight.w800, color: SL.teal)),
              TextSpan(
                  text: ' ${gig.priceType.isEmpty ? 'flat rate' : gig.priceType.toLowerCase()} · ${gig.turnaround}',
                  style: SL.manrope(11, color: SL.muted)),
            ]),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.visibility_outlined, size: 13, color: SL.muted),
                  const SizedBox(width: 4),
                  Text('${gig.viewsCount} views', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.event_available_outlined, size: 13, color: SL.muted),
                  const SizedBox(width: 4),
                  Text('$gigBookingsCount bookings', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, size: 13, color: SL.amber),
                  const SizedBox(width: 3),
                  Text('${gig.workerRating} (${gig.reviewCount})',
                      style: SL.manrope(11.5, color: SL.ink, weight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ],
      ),
      footer: Column(
        children: [
          if (gig.whatsIncluded.isNotEmpty) ...[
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
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () => setState(() {
                    _filteredGigTitle = gig.title;
                    _currentTab = WorkerGigsTab.bookingRequests;
                    _selectedBookingFilter = BookingFilterStatus.all;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(12), boxShadow: SL.cardShadow),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.confirmation_number_outlined, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text('Bookings ($gigBookingsCount)', style: SL.sora(12.5, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () async {
                    final deleted = await Navigator.pushNamed(context, Routes.workerGigDetail, arguments: gig);
                    if (deleted == true) {
                      setState(() => _myGigs.removeAt(index));
                    } else {
                      setState(() {});
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: SL.border, width: 1.4), borderRadius: BorderRadius.circular(12)),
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
            ],
          ),
        ],
      ),
    );
  }

  // --- TAB 2: CLIENT BOOKINGS SECTION WITH STATUS FILTERS & RESCHEDULE PROPOSAL ---
  Widget _buildBookingRequestsTab(List<Booking> allBookings) {
    List<Booking> filteredList = List.from(allBookings);

    // Apply Gig Title Filter
    if (_filteredGigTitle != null) {
      filteredList = filteredList
          .where((b) => b.service.toLowerCase().contains(_filteredGigTitle!.toLowerCase()) || b.service == _filteredGigTitle)
          .toList();
    }

    // Apply Status Filter
    if (_selectedBookingFilter == BookingFilterStatus.pending) {
      filteredList = filteredList.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.proposed).toList();
    } else if (_selectedBookingFilter == BookingFilterStatus.confirmed) {
      filteredList = filteredList.where((b) => b.status == BookingStatus.confirmed).toList();
    } else if (_selectedBookingFilter == BookingFilterStatus.completed) {
      filteredList = filteredList.where((b) => b.status == BookingStatus.past).toList();
    } else if (_selectedBookingFilter == BookingFilterStatus.cancelled) {
      filteredList = filteredList.where((b) => b.status == BookingStatus.declined).toList();
    }

    final pendingTotal = allBookings.where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.proposed).length;
    final confirmedTotal = allBookings.where((b) => b.status == BookingStatus.confirmed).length;
    final completedTotal = allBookings.where((b) => b.status == BookingStatus.past).length;
    final cancelledTotal = allBookings.where((b) => b.status == BookingStatus.declined).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
      children: [
        // Gig Filter Banner (if filtered by a specific gig card)
        if (_filteredGigTitle != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2F1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SL.teal.withValues(alpha: .3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.filter_alt_outlined, size: 16, color: SL.tealDeep),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bookings for: $_filteredGigTitle',
                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.tealDeep),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _filteredGigTitle = null),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    child: Text('Clear filter', style: SL.sora(11, weight: FontWeight.w700, color: SL.tealDeep)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Status Filter Chips (All | Pending | Confirmed | Completed | Cancelled)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _statusFilterChip('All (${allBookings.length})', BookingFilterStatus.all),
              const SizedBox(width: 8),
              _statusFilterChip('Pending ($pendingTotal)', BookingFilterStatus.pending),
              const SizedBox(width: 8),
              _statusFilterChip('Confirmed ($confirmedTotal)', BookingFilterStatus.confirmed),
              const SizedBox(width: 8),
              _statusFilterChip('Completed ($completedTotal)', BookingFilterStatus.completed),
              const SizedBox(width: 8),
              _statusFilterChip('Cancelled ($cancelledTotal)', BookingFilterStatus.cancelled),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Section Title & Counter
        Row(
          children: [
            const Expanded(child: SLSectionLabel('Client Booking Requests')),
            Text('${filteredList.length} items', style: SL.manrope(12, color: SL.muted)),
          ],
        ),
        const SizedBox(height: 10),

        if (filteredList.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 38, color: SL.muted),
                const SizedBox(height: 10),
                Text('No bookings found', style: SL.sora(14, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Client requests matching the selected filter will appear here.',
                    style: SL.manrope(12.5, color: SL.muted), textAlign: TextAlign.center),
              ],
            ),
          )
        else
          for (int i = 0; i < filteredList.length; i++) ...[
            _bookingRequestCard(filteredList[i]),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  Widget _statusFilterChip(String label, BookingFilterStatus status) {
    final isSelected = _selectedBookingFilter == status;
    return GestureDetector(
      onTap: () => setState(() => _selectedBookingFilter = status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? SL.teal : SL.bgSubtle,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: isSelected ? SL.teal : SL.border),
          boxShadow: isSelected ? SL.cardShadow : null,
        ),
        child: Text(
          label,
          style: SL.manrope(12,
              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : SL.ink),
        ),
      ),
    );
  }

  Widget _bookingRequestCard(Booking booking) {
    final isPending = booking.status == BookingStatus.pending;
    final isProposed = booking.status == BookingStatus.proposed;
    final isConfirmed = booking.status == BookingStatus.confirmed;
    final isDeclined = booking.status == BookingStatus.declined;

    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Avatar, Client Name, Ref Code & Status Badge
          Row(
            children: [
              SLAvatar(
                booking.clientInitials,
                size: 44,
                gradient: SL.avatarTeal,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.clientName, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.star_rounded, size: 11, color: SL.gold),
                        ),
                        TextSpan(text: ' ${displayClientRating(booking)} · '),
                        TextSpan(text: booking.ref),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isProposed
                      ? const Color(0xFFE0F2F1)
                      : (isPending
                          ? const Color(0xFFFFF3E0)
                          : (isConfirmed
                              ? const Color(0xFFE8F5E9)
                              : (isDeclined ? const Color(0xFFFFEBEE) : SL.bgSubtle))),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  isProposed
                      ? 'RESCHEDULE PROPOSED'
                      : (isPending
                          ? 'PENDING ACCEPTANCE'
                          : (isConfirmed
                              ? 'CONFIRMED'
                              : (isDeclined ? 'CANCELLED' : 'COMPLETED'))),
                  style: SL.manrope(11,
                      weight: FontWeight.w800,
                      color: isProposed
                          ? SL.tealDeep
                          : (isPending
                              ? const Color(0xFFE65100)
                              : (isConfirmed
                                  ? const Color(0xFF2E7D32)
                                  : (isDeclined ? SL.redDark : SL.body)))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Appointment & Location Surface Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SL.bgSubtle,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: SL.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.build_outlined, size: 14, color: SL.teal),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(booking.service,
                          style: SL.sora(13, weight: FontWeight.w800, color: SL.ink),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 14, color: SL.teal),
                    const SizedBox(width: 6),
                    Text(booking.dateLabel, style: SL.sora(12.5, weight: FontWeight.w700, color: SL.ink)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 14, color: SL.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(booking.address,
                          style: SL.manrope(12, color: SL.body), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.payments_outlined, size: 14, color: isDeclined ? SL.muted : SL.tealDeep),
                    const SizedBox(width: 6),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '\$${booking.total.toStringAsFixed(0)}',
                            style: SL.sora(13, weight: FontWeight.w800, color: isDeclined ? SL.muted : SL.tealDeep)),
                        TextSpan(
                            text: isDeclined ? ' (cancelled - no payment)' : ' cash to receive on arrival',
                            style: SL.manrope(11.5, color: SL.muted)),
                      ]),
                    ),
                  ],
                ),
                if (booking.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SL.border),
                    ),
                    child: Text('"${booking.description}"',
                        style: SL.manrope(12, color: SL.body, height: 1.4)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Action Buttons Bar
          Row(
            children: [
              // CHAT WITH CLIENT BUTTON
              Expanded(
                flex: (isPending || isProposed) ? 5 : 10,
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': booking.clientId, 'partnerName': booking.clientName}),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2F1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: SL.tealDeep),
                        const SizedBox(width: 6),
                        Text('Chat', style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
                      ],
                    ),
                  ),
                ),
              ),
              if (isPending || isProposed) ...[
                const SizedBox(width: 8),
                // CHANGE SCHEDULE BUTTON (Only available before confirmation!)
                Expanded(
                  flex: 6,
                  child: GestureDetector(
                    onTap: () => _openRescheduleSheet(booking),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: SL.border, width: 1.4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.edit_calendar_rounded, size: 14, color: SL.ink),
                          const SizedBox(width: 5),
                          Text('Reschedule', style: SL.sora(12, weight: FontWeight.w800, color: SL.ink)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (isPending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Builder(
                    builder: (ctx) {
                      final ctrl = ctx.watch<BookingController>();
                      final isAccepting = ctrl.isAccepting(booking.id) || ctrl.isAccepting(booking.ref);
                      return GestureDetector(
                        onTap: isAccepting
                            ? null
                            : () {
                                ctrl.accept(booking);
                                slSnack(context, 'Booking request accepted!');
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isAccepting ? SL.teal.withValues(alpha: .6) : SL.teal,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: SL.cardShadow,
                          ),
                          child: isAccepting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Text('Accept Request', style: SL.sora(12.5, weight: FontWeight.w800, color: Colors.white)),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    context.read<BookingController>().decline(booking);
                    slSnack(context, 'Booking request declined');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: SL.redBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SL.redBorder),
                    ),
                    child: Text('Decline', style: SL.sora(12.5, weight: FontWeight.w700, color: SL.redDark)),
                  ),
                ),
              ],
            ),
          ] else if (isConfirmed) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                context.read<BookingController>().select(booking);
                Navigator.pushNamed(context, Routes.completeJob, arguments: booking);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  border: Border.all(color: const Color(0xFF81C784)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 16, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 6),
                    Text('Mark Job Completed', style: SL.sora(12.5, weight: FontWeight.w800, color: const Color(0xFF2E7D32))),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- WORKER PROPOSES NEW SCHEDULE TO CLIENT SHEET ---
  void _openRescheduleSheet(Booking booking) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    String selectedTimeSlot = '4:00 PM - 5:30 PM';

    const timeSlots = [
      '9:00 AM - 10:30 AM',
      '11:00 AM - 12:30 PM',
      '2:00 PM - 3:30 PM',
      '4:00 PM - 5:30 PM',
      '6:00 PM - 7:30 PM',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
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
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(color: SL.border, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.edit_calendar_rounded, size: 20, color: SL.tealDeep),
                  const SizedBox(width: 8),
                  Text('Propose New Schedule', style: SL.sora(17, weight: FontWeight.w800, color: SL.ink)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: const Icon(Icons.close_rounded, size: 20, color: SL.muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('Select a new date & time slot to proposal to ${booking.clientName}.',
                  style: SL.manrope(12.5, color: SL.muted)),
              const SizedBox(height: 16),
              const SLFieldLabel('Select Proposed Date'),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) {
                    setSheetState(() => selectedDate = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: SL.bgSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SL.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_outlined, size: 16, color: SL.teal),
                      const SizedBox(width: 10),
                      Text(
                        '${selectedDate.month}/${selectedDate.day}/${selectedDate.year}',
                        style: SL.sora(13.5, weight: FontWeight.w700, color: SL.ink),
                      ),
                      const Spacer(),
                      Text('Change', style: SL.manrope(12, weight: FontWeight.w700, color: SL.teal)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SLFieldLabel('Select Proposed Time Slot'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: timeSlots.map((slot) {
                  final isSelected = selectedTimeSlot == slot;
                  return GestureDetector(
                    onTap: () => setSheetState(() => selectedTimeSlot = slot),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? SL.teal : SL.bgSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isSelected ? SL.teal : SL.border),
                      ),
                      child: Text(
                        slot,
                        style: SL.manrope(12,
                            weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : SL.ink),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () {
                  context.read<BookingController>().propose(
                        booking,
                        '${selectedDate.month}/${selectedDate.day}',
                        selectedTimeSlot,
                      );
                  Navigator.pop(ctx);
                  slSnack(context, 'Reschedule proposal sent to ${booking.clientName}!');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: SL.teal,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: SL.cardShadowLg,
                  ),
                  child: Text('Send Reschedule Proposal',
                      style: SL.sora(14, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricStatTile({
    required IconData icon,
    required String label,
    required String value,
    Color? iconColor,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: iconColor ?? SL.teal),
            const SizedBox(width: 4),
            Text(value, style: SL.sora(15, weight: FontWeight.w800, color: SL.ink)),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: SL.manrope(11, color: SL.muted)),
      ],
    );
  }
}
