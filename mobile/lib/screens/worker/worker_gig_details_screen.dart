import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

enum DateFilterRange { today, thisMonth, custom }

/// Worker — Dedicated Gig Details & Analytics Screen.
class WorkerGigDetailsScreen extends StatefulWidget {
  const WorkerGigDetailsScreen({super.key});

  @override
  State<WorkerGigDetailsScreen> createState() => _WorkerGigDetailsScreenState();
}

class _WorkerGigDetailsScreenState extends State<WorkerGigDetailsScreen> {
  ServiceGig? _gig;
  bool _initialized = false;
  DateFilterRange _selectedRange = DateFilterRange.thisMonth;
  DateTime _fromDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _toDate = DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is ServiceGig) {
        _gig = args;
        if (_gig!.workerId.isNotEmpty) {
          context.read<ReviewController>().load(_gig!.workerId);
        }
      }
      _initialized = true;
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _fromDate : _toDate,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_gig == null) {
      return const Scaffold(
        body: SafeArea(
          child: SLEmptyState(
            icon: Icons.help_outline_rounded,
            title: 'Gig unavailable',
            subtitle: "We couldn't open this gig — head back and try again.",
          ),
        ),
      );
    }
    final gig = _gig!;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: gig.title,
                  subtitle: '${gig.category} · ${gig.price}',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 40),
                    children: [
                      // Category & Price Header Banner Card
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
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () async {
                              final gigCtrl = context.read<GigController>();
                              try {
                                await gigCtrl.toggleGigActive(gig);
                                if (context.mounted) {
                                  setState(() {
                                    gig.isActive = !gig.isActive;
                                  });
                                  slSnack(context, gig.isActive ? 'Gig activated' : 'Gig paused');
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  slSnack(context, 'Failed to update gig status', icon: Icons.error_outline);
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: gig.isActive ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                    color: gig.isActive ? const Color(0xFF81C784) : const Color(0xFFE57373)),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    gig.isActive ? Icons.check_circle_rounded : Icons.pause_circle_rounded,
                                    size: 13,
                                    color: gig.isActive ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    gig.isActive ? 'Active' : 'Paused',
                                    style: SL.manrope(11,
                                        weight: FontWeight.w800,
                                        color: gig.isActive ? const Color(0xFF2E7D32) : const Color(0xFFC62828)),
                                  ),
                                ],
                              ),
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
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: gig.photos.isEmpty
                            ? const SLPhotoPlaceholder(height: 220, radius: 16)
                            : Image.memory(gig.photos.first, height: 220, width: double.infinity, fit: BoxFit.cover),
                      ),
                      const SizedBox(height: 14),
                      Text(gig.title, style: SL.sora(18, weight: FontWeight.w800, color: SL.ink)),
                      const SizedBox(height: 8),
                      Text(gig.description, style: SL.manrope(13.5, color: SL.body, height: 1.55)),
                      const SizedBox(height: 20),

                      // What's Included Checklist
if (gig.whatsIncluded.isNotEmpty) ...[
                      const SLSectionLabel('What\'s Included in this Service'),
                      const SizedBox(height: 10),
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
                      const SizedBox(height: 24),

],
                      // DATE RANGE FILTER FOR STATS & EARNINGS
                      Row(
                        children: [
                          const Expanded(child: SLSectionLabel('Gig Analytics & Earnings')),
                          const Icon(Icons.insights_rounded, size: 16, color: SL.teal),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _filterChip('Today', DateFilterRange.today),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _filterChip('This Month', DateFilterRange.thisMonth),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _filterChip('Custom Date', DateFilterRange.custom),
                          ),
                        ],
                      ),

                      // Custom Date Range Pickers (From Date -> To Date)
                      if (_selectedRange == DateFilterRange.custom) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _pickDate(true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: SL.border),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.calendar_month_outlined, size: 14, color: SL.teal),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'From: ${_fromDate.month}/${_fromDate.day}/${_fromDate.year}',
                                          style: SL.manrope(12, weight: FontWeight.w700, color: SL.ink),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _pickDate(false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: SL.border),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.calendar_month_outlined, size: 14, color: SL.teal),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'To: ${_toDate.month}/${_toDate.day}/${_toDate.year}',
                                          style: SL.manrope(12, weight: FontWeight.w700, color: SL.ink),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Analytics Metrics Cards
                      SLCard(
                        radius: 18,
                        padding: const EdgeInsets.all(16),
                        shadow: SL.cardShadowLg,
                        child: Row(
                          children: [
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.ads_click_rounded,
                                label: 'Clicks / Views',
                                value: '${gig.viewsCount}',
                              ),
                            ),
                            Container(width: 1, height: 32, color: SL.divider),
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.calendar_month_outlined,
                                label: 'Bookings',
                                value: '${gig.bookingsCount}',
                              ),
                            ),
                            Container(width: 1, height: 32, color: SL.divider),
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.payments_outlined,
                                label: 'Cash Earnings',
                                value: () {
                                  final unitPrice = double.tryParse(gig.price.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0.0;
                                  return '\$${(unitPrice * gig.bookingsCount).round()}';
                                }(),
                                iconColor: SL.teal,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // CLIENT RATINGS & REVIEWS SECTION
                      Builder(builder: (context) {
                        final rc = context.watch<ReviewController>();
                        final gigReviews = rc.reviews;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(child: SLSectionLabel('Client Ratings & Reviews')),
                                if (rc.summary.total == 0)
                                  Text('New',
                                      style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink))
                                else
                                  Row(
                                    children: [
                                      const Icon(Icons.star_rounded, size: 16, color: SL.amber),
                                      const SizedBox(width: 4),
                                      Text('${rc.summary.avgRating!.toStringAsFixed(1)} ★',
                                          style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (gigReviews.isEmpty)
                              Text('No reviews yet for this gig.',
                                  style: SL.manrope(13, color: SL.hint))
                            else
                              Column(
                                children: [
                                  for (var i = 0; i < gigReviews.length; i++) ...[
                                    _reviewCard(
                                      clientInitials: gigReviews[i].initials,
                                      clientName: gigReviews[i].authorName,
                                      date: gigReviews[i].whenLabel,
                                      rating: gigReviews[i].rating,
                                      reviewText: gigReviews[i].comment,
                                    ),
                                    if (i != gigReviews.length - 1) const SizedBox(height: 10),
                                  ],
                                ],
                              ),
                          ],
                        );
                      }),

                      const SizedBox(height: 30),

                      // BOTTOM EDIT & DELETE BUTTONS
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () async {
                                final updated = await Navigator.pushNamed(context, Routes.createGig, arguments: gig);
                                if (updated is ServiceGig) {
                                  setState(() => _gig = updated);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: SL.teal,
                                  borderRadius: BorderRadius.circular(SL.rBtn),
                                  boxShadow: SL.cardShadowLg,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.edit_rounded, size: 18, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Text('Edit Service Gig',
                                        style: SL.sora(14, weight: FontWeight.w800, color: Colors.white)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () async {
                              final gigCtrl = context.read<GigController>();
                              final nav = Navigator.of(context);
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
                                  title: Text('Delete this gig?', style: SL.sora(16)),
                                  content: Text('Clients will no longer see it. This can\u2019t be undone.',
                                      style: SL.manrope(13, color: SL.body, height: 1.5)),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: Text('Keep gig', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: Text('Delete', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed != true || !context.mounted) return;
                              try {
                                await gigCtrl.deleteGig(gig.id);
                                if (context.mounted) {
                                  slSnack(context, 'Gig deleted');
                                  nav.pop(true);
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
                                  slSnack(context, 'Could not delete the gig: $msg', icon: Icons.error_outline);
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                color: SL.redBg,
                                borderRadius: BorderRadius.circular(SL.rBtn),
                                border: Border.all(color: SL.redBorder),
                              ),
                              child: const Icon(Icons.delete_outline_rounded, size: 20, color: SL.redDark),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, DateFilterRange range) {
    final isSelected = _selectedRange == range;
    return GestureDetector(
      onTap: () => setState(() => _selectedRange = range),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? SL.teal : SL.bgSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? SL.teal : SL.border),
        ),
        child: Text(
          label,
          style: SL.manrope(11.5,
              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : SL.ink),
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

  Widget _reviewCard({
    required String clientInitials,
    required String clientName,
    required String date,
    required int rating,
    required String reviewText,
  }) {
    return SLCard(
      radius: 14,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(clientInitials, size: 34, gradient: SL.avatarTeal),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(clientName, style: SL.sora(13.5, weight: FontWeight.w800)),
                    Text(date, style: SL.manrope(11, color: SL.muted)),
                  ],
                ),
              ),
              Row(
                children: List.generate(
                  rating,
                  (index) => const Icon(Icons.star_rounded, size: 14, color: SL.amber),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('"$reviewText"', style: SL.manrope(12, color: SL.body, height: 1.45)),
        ],
      ),
    );
  }
}
