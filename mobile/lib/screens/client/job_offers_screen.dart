import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Z2 — Job Offers received (client). Reads the posted job and turns an
/// accepted offer into a real booking.
class JobOffersScreen extends StatelessWidget {
  const JobOffersScreen({super.key});

  Future<void> _accept(BuildContext context, JobOffer offer) async {
    final job = context.read<JobController>().current;
    final booking = context.read<BookingController>();
    final matches = MockData.pros.where((p) => p.name == offer.name);
    booking.startFor(matches.isNotEmpty ? matches.first : MockData.marcus);
    final price = double.tryParse(offer.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
    booking.update((d) {
      d.issueType = job?.title ?? 'Kitchen sink leak repair';
      d.description = job?.description ?? '';
      d.address = job?.location ?? d.address;
      d.visitFee = 0;
      d.repairEst = price;
    });
    await booking.confirm();
    if (!context.mounted) return;
    Navigator.pushNamed(context, Routes.bookingConfirmed);
  }

  @override
  Widget build(BuildContext context) {
    final job = context.watch<JobController>().current;
    final title = job?.title ?? 'Kitchen sink leak repair';
    final views = job?.views ?? 14;
    final offerCount = job?.offers ?? 3;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'My job post',
              subtitle: title,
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
                    Text('Active',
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
                  for (final offer in MockData.offers) ...[
                    _OfferCard(offer: offer, onAccept: () => _accept(context, offer)),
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
  const _OfferCard({required this.offer, required this.onAccept});
  final JobOffer offer;
  final VoidCallback onAccept;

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
                  onTap: onAccept,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(11)),
                    child: Text('✓ Accept Offer', style: SL.sora(13, color: Colors.white)),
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
