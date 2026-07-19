import 'package:flutter/material.dart';

/// Design tokens extracted from `Design/ServLocal App (standalone).html`,
/// scoped to the prototype's 41 phone frames so gallery chrome (the mockup
/// bezel and its captions) is excluded.
///
/// Light-only: the approved design defines no dark mode.
class AppColors {
  const AppColors._();

  // Brand
  static const teal = Color(0xFF0097A7);
  static const tealDark = Color(0xFF00838F);
  static const green = Color(0xFF22C55E);
  static const greenDark = Color(0xFF15803D);

  // Surfaces
  static const background = Color(0xFFF5F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF8FAFC);
  static const surfaceMuted = Color(0xFFF0F2F5);
  static const surfaceInk = Color(0xFF1A1A2E);

  // Text
  static const textPrimary = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B7280);
  static const textTertiary = Color(0xFF9AA3B2);
  static const textSlate = Color(0xFF3A4254);
  static const textDisabled = Color(0xFFC2C8D2);
  static const onPrimary = Color(0xFFFFFFFF);

  // Borders
  static const border = Color(0xFFE6EAF0);
  static const borderSubtle = Color(0xFFEEF1F5);

  // Tints
  static const successTint = Color(0x1F22C55E); // green @ 12%
  static const tealTint = Color(0x1A0097A7); // teal  @ 10%
  static const infoTint = Color(0xFFE8F0FF);
  static const warningTint = Color(0xFFFFF6DA);
  static const successSurface = Color(0xFFE5F7EC); // pale green surface tint
  static const successBorder = Color(0xFFD1FADF); // green border for success cards
  static const success = greenDark; // green body text for success states
  static const whiteAlpha18 = Color(0x2EFFFFFF); // white @ 18%

  // Status
  static const error = Color(0xFFEF4444);
  static const warningText = Color(0xFFB45309);
}
