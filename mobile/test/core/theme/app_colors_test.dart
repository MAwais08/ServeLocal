import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';

void main() {
  group('AppColors', () {
    test('brand and surface tokens match the approved design', () {
      expect(AppColors.teal, const Color(0xFF0097A7));
      expect(AppColors.tealDark, const Color(0xFF00838F));
      expect(AppColors.green, const Color(0xFF22C55E));
      expect(AppColors.background, const Color(0xFFF5F7FA));
      expect(AppColors.surface, const Color(0xFFFFFFFF));
      expect(AppColors.surfaceInk, const Color(0xFF1A1A2E));
    });

    test('text tokens match the approved design', () {
      expect(AppColors.textPrimary, const Color(0xFF1A1A2E));
      expect(AppColors.textSecondary, const Color(0xFF6B7280));
      expect(AppColors.textTertiary, const Color(0xFF9AA3B2));
      expect(AppColors.textSlate, const Color(0xFF3A4254));
    });

    test('successTint is green at 12% alpha', () {
      expect(AppColors.successTint, const Color(0x1F22C55E));
    });
  });
}
