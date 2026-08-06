import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Full ratings & reviews screen — summary + distribution + review cards.
/// Reached from a pro's profile ("See all") and the worker "My Reviews" row.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final workerName = args is Map ? args['workerName'] as String? : null;
    final reviews = workerName == null
        ? MockData.reviews
        : MockData.reviews.where((r) => r.workerName == workerName).toList();
    final total = reviews.length;
    final sum = reviews.fold<int>(0, (s, r) => s + r.rating);
    final avg = total == 0 ? 0.0 : sum / total;
    final dist = {for (var s = 5; s >= 1; s--) s: reviews.where((r) => r.rating == s).length};

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Reviews', subtitle: 'What clients say'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  _summary(avg, total, dist),
                  const SizedBox(height: 18),
                  Text('$total reviews', style: SL.sora(15.5)),
                  const SizedBox(height: 10),
                  if (reviews.isEmpty)
                    const SLEmptyState(
                      icon: Icons.star_border_rounded,
                      title: 'No reviews yet',
                      subtitle: 'Submitted reviews will appear here.',
                    )
                  else
                    for (var i = 0; i < reviews.length; i++) ...[
                      _ReviewCard(review: reviews[i]),
                      if (i != reviews.length - 1) const SizedBox(height: 11),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(double avg, int total, Map<int, int> dist) {
    return SLCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            children: [
              Text(avg.toStringAsFixed(1),
                  style: SL.sora(38, weight: FontWeight.w800, color: SL.teal, spacing: -.1)),
              const SizedBox(height: 2),
              SLStars(filled: avg.round(), size: 13),
              const SizedBox(height: 5),
              Text('$total reviews', style: SL.manrope(11.5, color: SL.hint)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (final entry in dist.entries) _distRow(entry.key, entry.value, total),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _distRow(int star, int count, int total) {
    final frac = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text('$star', style: SL.manrope(11, weight: FontWeight.w700, color: SL.muted)),
          const SizedBox(width: 3),
          const Icon(Icons.star_rounded, size: 11, color: SL.gold),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Container(
                height: 6,
                color: SL.divider,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: frac,
                  child: Container(color: SL.teal),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 16,
            child: Text('$count',
                textAlign: TextAlign.right, style: SL.manrope(11, color: SL.hint)),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final displayName = !review.targetWasWorker && review.clientName != null
        ? 'Client: ${review.clientName}'
        : review.name;

    return SLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(review.initials, gradient: review.gradient, size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: SL.manrope(13.5, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    SLStars(filled: review.rating, size: 11),
                  ],
                ),
              ),
              Text(review.when, style: SL.manrope(11, color: SL.hint)),
            ],
          ),
          const SizedBox(height: 10),
          Text(review.text, style: SL.manrope(12.5, color: SL.body, height: 1.55)),
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in review.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: SL.teal.withValues(alpha: .07),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_rounded, size: 11, color: SL.teal),
                        const SizedBox(width: 4),
                        Text(tag,
                            style: SL.manrope(11, weight: FontWeight.w700, color: SL.tealText)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
