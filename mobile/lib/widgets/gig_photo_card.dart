import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme.dart';
import 'common.dart';
import 'motion.dart';

/// Photo-hero card shared by gig-browsing (client Explore Gigs) and
/// gig-management (worker My Gigs) lists. Callers own the info row,
/// description, and footer content since the two screens' actions differ;
/// this widget only owns the shared photo/title/motion chrome.
class SLGigPhotoCard extends StatelessWidget {
  const SLGigPhotoCard({
    super.key,
    required this.categoryLabel,
    required this.title,
    required this.footer,
    this.photoUrl,
    this.trailingPhotoControl,
    this.infoRow,
    this.descriptionText,
    this.onTitleTap,
    this.animationIndex = 0,
  });

  final String categoryLabel;
  final String title;
  final Widget footer;
  final String? photoUrl;
  final Widget? trailingPhotoControl;
  final Widget? infoRow;
  final String? descriptionText;
  final VoidCallback? onTitleTap;

  /// Position of this card in its list — staggers the entrance animation so
  /// cards rise in one after another instead of all at once.
  final int animationIndex;

  @override
  Widget build(BuildContext context) {
    final card = SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                _photo(),
                Positioned(
                  top: 9,
                  left: 9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(categoryLabel,
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDark)),
                  ),
                ),
                if (trailingPhotoControl != null)
                  Positioned(top: 9, right: 9, child: trailingPhotoControl!),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onTitleTap,
            child: Text(title, style: SL.sora(15.5, weight: FontWeight.w800, color: SL.ink)),
          ),
          if (descriptionText != null && descriptionText!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(descriptionText!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SL.manrope(12.5, color: SL.body, height: 1.45)),
          ],
          if (infoRow != null) ...[const SizedBox(height: 12), infoRow!],
          const SizedBox(height: 14),
          const Divider(height: 1, color: SL.divider),
          const SizedBox(height: 12),
          footer,
        ],
      ),
    );

    return card
        .animate(delay: slMotion(context, (animationIndex * 90).ms))
        .fadeIn(duration: slMotion(context, 320.ms), curve: Curves.easeOut)
        .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms), curve: Curves.easeOut);
  }

  Widget _photo() {
    if (photoUrl == null || photoUrl!.isEmpty) {
      return const SLPhotoPlaceholder(height: 160, radius: 0);
    }
    return CachedNetworkImage(
      imageUrl: photoUrl!,
      height: 160,
      width: double.infinity,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) => const SLPhotoPlaceholder(height: 160, radius: 0),
      errorWidget: (_, __, ___) => const SLPhotoPlaceholder(height: 160, radius: 0),
    );
  }
}
