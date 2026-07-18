import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Diameters measured from the design's avatar circles.
enum AvatarSize { sm, md, lg }

extension AvatarSizeX on AvatarSize {
  double get diameter => switch (this) {
        AvatarSize.sm => 36,
        AvatarSize.md => 46,
        AvatarSize.lg => 64,
      };

  double get fontSize => switch (this) {
        AvatarSize.sm => 12,
        AvatarSize.md => 14,
        AvatarSize.lg => 20,
      };
}

/// A circular avatar showing an image, or initials as the fallback.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.initials,
    this.imageUrl,
    this.size = AvatarSize.md,
  });

  final String initials;
  final String? imageUrl;
  final AvatarSize size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.diameter,
      height: size.diameter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.tealTint,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: imageUrl != null
              ? Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => _initials(),
                )
              : _initials(),
        ),
      ),
    );
  }

  Widget _initials() => Center(
        child: Text(
          initials,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.teal,
            fontSize: size.fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}
