import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// Worker · Services & Pricing (My Gigs Storefront Grid).
/// Pure storefront and listing management screen matching Design 1a Phone A1.
class ServicesPricingScreen extends StatefulWidget {
  const ServicesPricingScreen({super.key});

  @override
  State<ServicesPricingScreen> createState() => _ServicesPricingScreenState();
}

class _ServicesPricingScreenState extends State<ServicesPricingScreen> {
  final List<ServiceGig> _myGigs = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GigController>().loadMyGigs();
        context.read<BookingController>().loadBookings();
        final id = context.read<SessionState>().user?.id;
        if (id != null && id.isNotEmpty) context.read<ReviewController>().load(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final gigCtrl = context.watch<GigController>();
    final bookingCtl = context.watch<BookingController>();
    final myGigs = gigCtrl.myGigs;
    final reviewSummary = context.watch<ReviewController>().summary;

    final allBookings = bookingCtl.bookings;
    final totalBookings = allBookings.length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                // Top Header matching Design 1a Phone A1
                _buildHeader(context, myGigs, totalBookings, reviewSummary),

                // Main Storefront Gigs Grid / List
                Expanded(
                  child: _buildStorefrontContent(myGigs, allBookings, gigCtrl.isLoading),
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

  // --- HEADER WITH METRICS & HERO CREATE GIG CTA (DESIGN 1A PHONE A1) ---
  Widget _buildHeader(BuildContext context, List<ServiceGig> myGigs, int totalBookings,
      ReviewSummary reviewSummary) {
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
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Gigs',
                    style: SL.sora(20, weight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${myGigs.length} listing${myGigs.length == 1 ? '' : 's'} · storefront & pricing',
                    style: SL.manrope(12, color: Colors.white.withValues(alpha: .85)),
                  ),
                  const SizedBox(height: 14),

                  // Metrics Row (Bookings & Rating)
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: .25)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$totalBookings',
                                style: SL.sora(16, weight: FontWeight.w800, color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.calendar_month_outlined, size: 12, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Bookings',
                                    style: SL.manrope(10, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .8)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: .25)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                reviewSummary.total > 0
                                    ? '${reviewSummary.avgRating!.toStringAsFixed(1)}★'
                                    : 'New',
                                style: SL.sora(16, weight: FontWeight.w800, color: Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Rating',
                                style: SL.manrope(10, weight: FontWeight.w600, color: Colors.white.withValues(alpha: .8)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Hero "+ Create New Gig" Action Card
                  GestureDetector(
                    onTap: () async {
                      final newGig = await Navigator.pushNamed(context, Routes.createGig);
                      if (newGig is ServiceGig) {
                        setState(() => _myGigs.insert(0, newGig));
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00A9B5), Color(0xFF0097A7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(SL.rBtn),
                        boxShadow: const [
                          BoxShadow(color: Color(0x660097A7), blurRadius: 16, offset: Offset(0, 6)),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: .22),
                            ),
                            child: const Center(
                              child: Icon(Icons.add, size: 15, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Create New Gig',
                            style: SL.sora(14, weight: FontWeight.w800, color: Colors.white),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .22),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '+ New',
                              style: SL.manrope(10.5, weight: FontWeight.w800, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- STOREFRONT GIGS LIST ---
  Widget _buildStorefrontContent(List<ServiceGig> myGigs, List<Booking> allBookings, bool isLoading) {
    if (isLoading && myGigs.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 110),
        children: const [
          SLSkeletonCard(),
          SizedBox(height: 12),
          SLSkeletonCard(),
        ],
      );
    }

    if (myGigs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_outlined, size: 48, color: SL.muted),
              const SizedBox(height: 14),
              Text(
                'No Gigs Listed Yet',
                style: SL.sora(16, weight: FontWeight.w800, color: SL.navy),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap "+ Create New Gig" above to publish your first service listing on the marketplace.',
                style: SL.manrope(13, color: SL.muted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
      children: [
        // Section Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'YOUR LISTED GIGS',
              style: SL.manrope(11, weight: FontWeight.w800, color: const Color(0xFF8A97A3), spacing: .6),
            ),
            Text(
              '${myGigs.length} gig${myGigs.length == 1 ? '' : 's'}',
              style: SL.manrope(11.5, weight: FontWeight.w500, color: SL.body),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // List of Storefront Gig Cards
        for (int i = 0; i < myGigs.length; i++) ...[
          _buildStorefrontGigCard(myGigs[i], i, allBookings),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  // --- STOREFRONT GIG CARD (MATCHING DESIGN 1A PHONE A1) ---
  Widget _buildStorefrontGigCard(ServiceGig gig, int index, List<Booking> allBookings) {
    final gigBookingsCount = allBookings
        .where((b) =>
            b.service.toLowerCase().contains(gig.category.toLowerCase()) ||
            b.service.toLowerCase().contains(gig.title.toLowerCase()) ||
            b.description.toLowerCase().contains(gig.category.toLowerCase()) ||
            b.description.toLowerCase().contains(gig.title.toLowerCase()) ||
            allBookings.length == 1)
        .length;

    final isPaused = !gig.isActive;

    return Opacity(
      opacity: isPaused ? 0.72 : 1.0,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SL.rCardLg),
          boxShadow: const [
            BoxShadow(color: Color(0x14082C34), blurRadius: 14, offset: Offset(0, 4)),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 16:9 Hero Photo / Category Gradient Banner
            Stack(
              children: [
                Container(
                  height: 130,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: _getCategoryGradient(gig.category),
                    image: gig.photoUrls.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(gig.photoUrls.first),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: gig.photoUrls.isEmpty
                      ? Center(
                          child: Text(
                            gig.category.toUpperCase(),
                            style: SL.sora(22, weight: FontWeight.w800, color: Colors.white.withValues(alpha: .22), spacing: 2),
                          ),
                        )
                      : null,
                ),

                // Category Pill (Top-Left)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      gig.category,
                      style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.tealDeep),
                    ),
                  ),
                ),

                // Paused Pill (Top-Right, if paused)
                if (isPaused)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .92),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Paused',
                        style: SL.manrope(10, weight: FontWeight.w800, color: const Color(0xFFB3423E)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 11),

            // Gig Title
            Text(
              gig.title,
              style: SL.sora(14.5, weight: FontWeight.w800, color: SL.navy),
            ),
            const SizedBox(height: 4),

            // Description
            Text(
              gig.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: SL.manrope(12, color: SL.body, height: 1.45),
            ),
            const SizedBox(height: 8),

            // Pricing & Turnaround
            Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: gig.price.isNotEmpty ? gig.price : '\$95',
                  style: SL.sora(15, weight: FontWeight.w700, color: SL.teal),
                ),
                TextSpan(
                  text: ' ${gig.priceType.isEmpty ? 'visit fee' : gig.priceType.toLowerCase()} · ${gig.turnaround.isNotEmpty ? gig.turnaround : '< 2 hrs'}',
                  style: SL.manrope(10.5, color: SL.muted),
                ),
              ]),
            ),
            const SizedBox(height: 7),

            // Meta Info (Bookings & Rating)
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 11, color: SL.muted),
                const SizedBox(width: 5),
                Text(
                  '$gigBookingsCount bookings',
                  style: SL.manrope(11, weight: FontWeight.w700, color: SL.muted),
                ),
                const SizedBox(width: 10),
                Text(
                  gig.reviewCount > 0
                      ? '★ ${gig.workerRating.toStringAsFixed(1)} (${gig.reviewCount})'
                      : 'New',
                  style: SL.manrope(11,
                      weight: FontWeight.w700,
                      color: gig.reviewCount > 0 ? SL.navy : SL.muted),
                ),
              ],
            ),

            const SizedBox(height: 11),
            Container(height: 1, color: const Color(0xFFF0F3F5)),
            const SizedBox(height: 11),

            // Action Buttons
            Row(
              children: [
                // Left: Bookings Button -> Opens Jobs screen with this gig's bookings
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        Routes.workerJobs,
                        arguments: {'gigTitle': gig.title, 'segment': 0},
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00A9B5), Color(0xFF0097A7)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                        boxShadow: const [
                          BoxShadow(color: Color(0x660097A7), blurRadius: 10, offset: Offset(0, 4)),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_month_outlined, size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            'Bookings ($gigBookingsCount)',
                            style: SL.sora(11.5, weight: FontWeight.w800, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Right: View Details Button -> Opens Gig Details
                Expanded(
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
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFE3EAED), width: 1.3),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Details',
                            style: SL.sora(11.5, weight: FontWeight.w800, color: SL.navy),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded, size: 13, color: SL.navy),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  LinearGradient _getCategoryGradient(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('clean')) {
      return const LinearGradient(colors: [Color(0xFF7C5CD6), Color(0xFF523B96)]);
    } else if (lower.contains('electr')) {
      return const LinearGradient(colors: [Color(0xFFE9A23B), Color(0xFFB8641F)]);
    } else if (lower.contains('paint')) {
      return const LinearGradient(colors: [Color(0xFF2979FF), Color(0xFF1565C0)]);
    } else if (lower.contains('lawn') || lower.contains('gard')) {
      return const LinearGradient(colors: [Color(0xFF4CAF50), Color(0xFF2E7D32)]);
    }
    // Default Plumbing / Handyman teal gradient
    return const LinearGradient(colors: [Color(0xFF0C7C88), Color(0xFF084F59)]);
  }
}
