import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Pill tones observed in the approved design.
enum PillTone {
  /// Green tint + green text — "Verified", "Available now".
  success,

  /// Solid green + white text — "BG Checked" on a photo.
  successSolid,

  /// Teal tint + teal text.
  teal,

  /// Dark ink + white text.
  ink,

  /// White at 18% + white text — used on the teal banner.
  onImage,
}

/// A small status badge. Radius 99 — the design's signature pill. Unlike
/// [PrimaryButton], which is 14.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.tone = PillTone.success});

  final String label;
  final PillTone tone;

  Color get _background => switch (tone) {
        PillTone.success => AppColors.successTint,
        PillTone.successSolid => AppColors.green,
        PillTone.teal => AppColors.tealTint,
        PillTone.ink => AppColors.surfaceInk,
        PillTone.onImage => AppColors.whiteAlpha18,
      };

  Color get _foreground => switch (tone) {
        PillTone.success => AppColors.green,
        PillTone.successSolid => AppColors.onPrimary,
        PillTone.teal => AppColors.teal,
        PillTone.ink => AppColors.onPrimary,
        PillTone.onImage => AppColors.onPrimary,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(
          color: _foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
