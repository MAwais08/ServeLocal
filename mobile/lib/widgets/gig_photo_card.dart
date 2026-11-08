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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      categoryLabel,
                      style: SL.manrope(
                        11.5,
                        weight: FontWeight.w800,
                        color: SL.tealDark,
                      ),
                    ),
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
            child: Text(
              title,
              style: SL.sora(15.5, weight: FontWeight.w800, color: SL.ink),
            ),
          ),
          if (descriptionText != null &&
              descriptionText!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              descriptionText!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: SL.manrope(12.5, color: SL.body, height: 1.45),
            ),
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
        .slideY(
          begin: .08,
          end: 0,
          duration: slMotion(context, 320.ms),
          curve: Curves.easeOut,
        );
  }

  Widget _photo() {
    if (photoUrl == null || photoUrl!.isEmpty) {
      return _CategoryPhotoPlaceholder(category: categoryLabel);
    }
    return CachedNetworkImage(
      imageUrl: photoUrl!,
      height: 160,
      width: double.infinity,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) =>
          _CategoryPhotoPlaceholder(category: categoryLabel),
      errorWidget: (_, __, ___) =>
          _CategoryPhotoPlaceholder(category: categoryLabel),
    );
  }
}

/// Loading placeholder shaped like [SLGigPhotoCard] — photo block, title +
/// description lines, an avatar row, then three button-shaped placeholders —
/// so a loading gig list never flashes a blank screen or a generic skeleton.
class SLGigCardSkeleton extends StatelessWidget {
  const SLGigCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SLSkeleton(height: 160, radius: 14),
          SizedBox(height: 12),
          SLSkeleton(width: 190, height: 15),
          SizedBox(height: 8),
          SLSkeleton(height: 12),
          SizedBox(height: 6),
          SLSkeleton(width: 140, height: 12),
          SizedBox(height: 14),
          Row(
            children: [
              SLSkeleton(width: 38, height: 38, radius: 19),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SLSkeleton(width: 110, height: 12),
                    SizedBox(height: 6),
                    SLSkeleton(width: 80, height: 10),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14),
          Divider(height: 1, color: SL.divider),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(flex: 5, child: SLSkeleton(height: 38, radius: 12)),
              SizedBox(width: 8),
              Expanded(flex: 5, child: SLSkeleton(height: 38, radius: 12)),
              SizedBox(width: 8),
              SLSkeleton(width: 40, height: 38, radius: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// (gradient, watermark icon) per service category — the colored-photo
/// fallback shown on a gig card until a real photo is uploaded, matching
/// the Discover & Bookings redesign's per-category card treatment.
(Gradient, IconData) _categoryPhotoStyle(String category) {
  final c = category.toLowerCase();
  if (c.contains('plumb')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0C7C88), Color(0xFF0A6470), Color(0xFF084F59)],
        stops: [0, .55, 1],
      ),
      Icons.water_drop_rounded,
    );
  }
  if (c.contains('clean')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF7C5CD6), Color(0xFF664BB8), Color(0xFF523B96)],
        stops: [0, .55, 1],
      ),
      Icons.cleaning_services_rounded,
    );
  }
  if (c.contains('electric')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE9A23B), Color(0xFFD6842A), Color(0xFFB8641F)],
        stops: [0, .55, 1],
      ),
      Icons.bolt_rounded,
    );
  }
  if (c.contains('ac') || c.contains('hvac')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3B82C4), Color(0xFF2D6BA8), Color(0xFF1F4F80)],
        stops: [0, .55, 1],
      ),
      Icons.ac_unit_rounded,
    );
  }
  if (c.contains('carpent')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFA9744F), Color(0xFF8B5A3C), Color(0xFF6B4226)],
        stops: [0, .55, 1],
      ),
      Icons.handyman_rounded,
    );
  }
  if (c.contains('paint')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE0598B), Color(0xFFC23E6E), Color(0xFF9E2F58)],
        stops: [0, .55, 1],
      ),
      Icons.format_paint_rounded,
    );
  }
  if (c.contains('lawn') || c.contains('landscap')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF4CAF6B), Color(0xFF3A9156), Color(0xFF2A7440)],
        stops: [0, .55, 1],
      ),
      Icons.grass_rounded,
    );
  }
  if (c.contains('appliance')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5B7A94), Color(0xFF496279), Color(0xFF374C5F)],
        stops: [0, .55, 1],
      ),
      Icons.kitchen_rounded,
    );
  }
  if (c.contains('tutor')) {
    return (
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5C6BC0), Color(0xFF4855A8), Color(0xFF37408C)],
        stops: [0, .55, 1],
      ),
      Icons.menu_book_rounded,
    );
  }
  return (
    const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF6B8A99), Color(0xFF56727F), Color(0xFF425A66)],
      stops: [0, .55, 1],
    ),
    Icons.build_circle_rounded,
  );
}

class _CategoryPhotoPlaceholder extends StatelessWidget {
  const _CategoryPhotoPlaceholder({required this.category});
  final String category;

  @override
  Widget build(BuildContext context) {
    final (gradient, icon) = _categoryPhotoStyle(category);
    return Container(
      // A placeholder carries no information, so it takes less room than a real photo.
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(gradient: gradient),
      child: Center(
        child: Icon(icon, size: 64, color: Colors.white.withValues(alpha: .2)),
      ),
    );
  }
}
