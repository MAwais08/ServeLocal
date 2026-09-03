import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Full ratings & reviews screen — summary (from the dedicated summary
/// endpoint) + distribution + review cards. Reached from a pro's profile
/// ("See all") and the worker "My Reviews" row; both pass `{'workerId': id}`.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  String? _workerId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_workerId != null) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    final id = args is Map ? args['workerId'] as String? : null;
    _workerId = id;
    if (id != null && id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ReviewController>().load(id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ReviewController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Reviews', subtitle: 'What clients say'),
            Expanded(child: _body(controller)),
          ],
        ),
      ),
    );
  }

  Widget _body(ReviewController controller) {
    if (_workerId == null || _workerId!.isEmpty) {
      return const SLEmptyState(
        icon: Icons.star_border_rounded,
        title: 'Reviews unavailable',
        subtitle: "This screen can't be opened without a worker.",
      );
    }
    if (controller.isLoading && controller.reviews.isEmpty && controller.summary.total == 0) {
      return const Center(child: CircularProgressIndicator(color: SL.teal));
    }
    if (controller.errorMessage != null) {
      return SLEmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load reviews",
        subtitle: controller.errorMessage,
      );
    }

    final summary = controller.summary;
    if (summary.total == 0) {
      return const SLEmptyState(
        icon: Icons.star_border_rounded,
        title: 'No reviews yet',
        subtitle: 'Once clients rate their completed jobs, their reviews show up here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
      children: [
        _summary(summary),
        const SizedBox(height: 18),
        Text('${summary.total} review${summary.total == 1 ? '' : 's'}', style: SL.sora(15.5)),
        const SizedBox(height: 10),
        for (var i = 0; i < controller.reviews.length; i++) ...[
          _ReviewCard(review: controller.reviews[i]),
          if (i != controller.reviews.length - 1) const SizedBox(height: 11),
        ],
      ],
    );
  }

  Widget _summary(ReviewSummary summary) {
    final avg = summary.avgRating ?? 0.0;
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
              Text('${summary.total} reviews', style: SL.manrope(11.5, color: SL.hint)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--)
                  _distRow(star, summary.distribution[star] ?? 0, summary.total),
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
  final ReviewItem review;

  @override
  Widget build(BuildContext context) {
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
                    Text(review.authorName, style: SL.manrope(13.5, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    SLStars(filled: review.rating, size: 11),
                  ],
                ),
              ),
              Text(review.whenLabel, style: SL.manrope(11, color: SL.hint)),
            ],
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(review.comment, style: SL.manrope(12.5, color: SL.body, height: 1.55)),
          ],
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
