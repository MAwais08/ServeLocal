import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_typography.dart';

void main() {
  group('AppTypography', () {
    test('display roles use Poppins at the normalized sizes', () {
      expect(AppTypography.displayLarge.fontFamily, 'Poppins');
      expect(AppTypography.displayLarge.fontSize, 26);
      expect(AppTypography.displayLarge.fontWeight, FontWeight.w700);

      expect(AppTypography.displayMedium.fontSize, 22);
      expect(AppTypography.titleLarge.fontSize, 18);
      expect(AppTypography.titleMedium.fontSize, 16);
    });

    test('body and label roles use Inter', () {
      expect(AppTypography.bodyLarge.fontFamily, 'Inter');
      expect(AppTypography.bodyLarge.fontSize, 16);
      expect(AppTypography.bodyMedium.fontSize, 14);
      expect(AppTypography.labelSmall.fontSize, 12);
    });

    test('no role is smaller than the 12px accessibility floor', () {
      final sizes = <double>[
        AppTypography.displayLarge.fontSize!,
        AppTypography.displayMedium.fontSize!,
        AppTypography.titleLarge.fontSize!,
        AppTypography.titleMedium.fontSize!,
        AppTypography.bodyLarge.fontSize!,
        AppTypography.bodyMedium.fontSize!,
        AppTypography.labelSmall.fontSize!,
      ];
      expect(sizes.every((s) => s >= 12), isTrue);
    });
  });
}
