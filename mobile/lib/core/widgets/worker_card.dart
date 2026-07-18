import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/app_card.dart';
import 'package:mobile/core/widgets/avatar.dart';
import 'package:mobile/core/widgets/pill.dart';

/// The app's most repeated unit — Home, Explore, Favourites, Job Offers.
class WorkerCard extends StatelessWidget {
  const WorkerCard({
    super.key,
    required this.name,
    required this.trade,
    required this.initials,
    this.imageUrl,
    this.rating,
    this.reviewCount,
    this.distance,
    this.price,
    this.isVerified = false,
    this.onTap,
  });

  final String name;
  final String trade;
  final String initials;
  final String? imageUrl;
  final double? rating;
  final int? reviewCount;
  final String? distance;
  final String? price;
  final bool isVerified;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(initials: initials, imageUrl: imageUrl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: AppTypography.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const Pill(label: 'Verified'),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(trade, style: AppTypography.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (rating != null)
                      _Meta(
                        icon: Icons.star_rounded,
                        iconColor: AppColors.green,
                        label: reviewCount != null
                            ? '${rating!.toStringAsFixed(1)} ($reviewCount)'
                            : rating!.toStringAsFixed(1),
                      ),
                    if (distance != null)
                      _Meta(icon: Icons.place_outlined, label: distance!),
                  ],
                ),
              ],
            ),
          ),
          if (price != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              price!,
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, this.iconColor});

  final IconData icon;
  final String label;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor ?? AppColors.textTertiary),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: AppTypography.labelSmall),
      ],
    );
  }
}
