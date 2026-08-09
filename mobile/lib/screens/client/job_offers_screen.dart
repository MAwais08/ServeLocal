import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Z2 — Job Offers received (client). Reads the posted job and turns an
/// accepted offer into a real booking.
class JobOffersScreen extends StatefulWidget {
  const JobOffersScreen({super.key});

  @override
  State<JobOffersScreen> createState() => _JobOffersScreenState();
}

class _JobOffersScreenState extends State<JobOffersScreen> {
  String? _acceptingOfferId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final job = context.read<JobController>().current;
      if (job != null && job.id.isNotEmpty && !job.id.startsWith('post-')) {
        context.read<JobController>().loadJobPostDetail(job.id);
      }
    });
  }

  Future<void> _accept(BuildContext context, JobOffer offer) async {
    if (_acceptingOfferId != null) return;
    setState(() => _acceptingOfferId = offer.id);

    final jobController = context.read<JobController>();
    final bookingController = context.read<BookingController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final job = jobController.current;

    final price = double.tryParse(offer.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
    final pro = Pro.fromJson({
      'id': offer.workerId.isNotEmpty ? offer.workerId : MockData.marcus.id,
      'fullName': offer.name,
      'trade': (job != null && job.category.isNotEmpty) ? job.category : 'Service Pro',
      'visitFee': price,
    });

    final offerPriceStr = offer.price.startsWith(r'$') ? offer.price : '\$${offer.price}';
    final acceptedBooking = Booking(
      id: job?.id ?? 'bk-${DateTime.now().millisecondsSinceEpoch}',
      ref: 'BK-#${job != null && job.id.length >= 6 ? job.id.substring(0, 6).toUpperCase() : "ACCEPTED"}',
      pro: pro,
      service: job?.title ?? 'Service Task',
      description: job?.description ?? '',
      dateLabel: 'Today',
      timeLabel: (job?.urgency != null && job!.urgency.isNotEmpty) ? job.urgency : 'ASAP',
      address: (job?.location != null && job!.location.isNotEmpty) ? job.location : 'Client Address',
      total: offerPriceStr,
      status: BookingStatus.confirmed,
    );

    bookingController.select(acceptedBooking);

    if (offer.id.isNotEmpty && job != null && job.id.isNotEmpty) {
      try {
        await jobController.acceptOffer(offer.id, jobPostId: job.id);
        await bookingController.loadBookings();
        final matchingInDb = bookingController.bookings.firstWhere(
          (b) => (b.id.isNotEmpty && b.id == job.id) || b.service.toLowerCase() == job.title.toLowerCase(),
          orElse: () => acceptedBooking,
        );
        bookingController.select(matchingInDb);
        if (!mounted) return;
        navigator.pushNamed(Routes.bookingConfirmed);
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() => _acceptingOfferId = null);
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to accept offer: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}')),
        );
        return;
      }
    }

    bookingController.startFor(pro);
    bookingController.update((d) {
      d.issueType = job?.title ?? 'Kitchen sink leak repair';
      d.description = job?.description ?? '';
      d.address = job?.location ?? d.address;
      d.visitFee = 0;
      d.repairEst = price;
    });
    await bookingController.confirm();
    if (!mounted) return;
    navigator.pushNamed(Routes.bookingConfirmed);
  }

  @override
  Widget build(BuildContext context) {
    final job = context.watch<JobController>().current;
    final title = job?.title ?? 'My job post';
    final views = job?.views ?? 0;
    final offersToDisplay = job?.offersList ?? <JobOffer>[];
    final offerCount = offersToDisplay.length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'My job post',
              subtitle: title,
              showBack: true,
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: SL.greenDot, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(job?.status == JobStatus.inProgress ? 'Filled' : 'Active',
                        style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
              bottom: Row(
                children: [
                  _HeaderStat(value: '$views', label: ' viewed'),
                  const SizedBox(width: 8),
                  _HeaderStat(value: '$offerCount', label: ' offers'),
                  const SizedBox(width: 8),
                  _HeaderStat(value: '', label: job?.urgency ?? 'ASAP'),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Offers ($offerCount)', style: SL.sora(15.5))),
                      Text('Best rated ▾',
                          style: SL.manrope(12, weight: FontWeight.w700, color: SL.muted)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (offersToDisplay.isEmpty)
                    const SLEmptyState(
                      icon: Icons.local_offer_outlined,
                      title: 'No offers yet',
                      subtitle: 'Local pros will review your job details and submit direct cash offers soon.',
                    )
                  else
                    for (final offer in offersToDisplay) ...[
                      _OfferCard(
                        offer: offer,
                        isAccepting: _acceptingOfferId == offer.id,
                        onAccept: () => _accept(context, offer),
                      ),
                      const SizedBox(height: 12),
                    ],
                  const SizedBox(height: 2),
                  Center(
                    child: Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Pay in cash when done · '),
                        TextSpan(
                            text: r'$0 platform fee',
                            style: SL.manrope(12, weight: FontWeight.w800, color: SL.green)),
                      ]),
                      style: SL.manrope(12, color: SL.hint),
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
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text.rich(
          TextSpan(children: [
            if (value.isNotEmpty)
              TextSpan(
                  text: value,
                  style: SL.manrope(14, weight: FontWeight.w800, color: Colors.white)),
            TextSpan(text: label),
          ]),
          style: SL.manrope(11.5, weight: FontWeight.w700, color: Colors.white),
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.onAccept,
    this.isAccepting = false,
  });
  final JobOffer offer;
  final VoidCallback onAccept;
  final bool isAccepting;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      border: offer.highlighted ? Border.all(color: SL.teal.withValues(alpha: .45), width: 1.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(offer.initials, gradient: offer.gradient, size: 46),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(offer.name,
                              style: SL.manrope(14, weight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 6),
                        const SLVerifiedIcon(size: 13),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(offer.meta, style: SL.manrope(11.5, color: SL.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(offer.price, style: SL.sora(17, weight: FontWeight.w800, color: SL.teal)),
                  Text(offer.time, style: SL.manrope(10.5, color: SL.hint)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(12)),
            child: Text('"${offer.message}"',
                style: SL.manrope(12.5, color: SL.body, height: 1.5).copyWith(fontStyle: FontStyle.italic)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 14,
                child: GestureDetector(
                  onTap: isAccepting ? null : onAccept,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isAccepting ? SL.teal.withValues(alpha: .6) : SL.teal,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: isAccepting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                          )
                        : Text('✓ Accept Offer', style: SL.sora(13, color: Colors.white)),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 10,
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': offer.name}),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: SL.border, width: 1.4),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text('Chat', style: SL.sora(13, color: SL.label)),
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
