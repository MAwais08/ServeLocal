import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

/// The 7 normalized type roles.
///
/// The approved design uses 14 sizes including deliberate half-pixels
/// (12.5px x176, 13.5px x112). Normalizing to 7 roles is an approved
/// deviation: it trades pixel-fidelity for a consistent scale, and lifts the
/// design's 11px text (147 uses) to a 12px accessibility floor.
///
/// Rounding rule: nearest step, ties round up — never smaller than the design.
class AppTypography {
  const AppTypography._();

  static const _display = 'Poppins';
  static const _body = 'Inter';

  /// 24–26px in the design. Screen titles.
  static const displayLarge = TextStyle(
    fontFamily: _display,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: -0.5,
  );

  /// 20–22px in the design. Section titles, banner headings.
  static const displayMedium = TextStyle(
    fontFamily: _display,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.3,
  );

  /// 17–18px in the design. Card titles.
  static const titleLarge = TextStyle(
    fontFamily: _display,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  /// 15–16px in the design, heading role.
  static const titleMedium = TextStyle(
    fontFamily: _display,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  /// 15–16px in the design, prose role.
  static const bodyLarge = TextStyle(
    fontFamily: _body,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  /// 13–14.5px in the design. Secondary copy.
  static const bodyMedium = TextStyle(
    fontFamily: _body,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  /// 11–12.5px in the design. Badges, captions, overlines.
  static const labelSmall = TextStyle(
    fontFamily: _body,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    height: 1.35,
  );
}
