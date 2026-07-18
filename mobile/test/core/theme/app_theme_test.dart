import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/app_typography.dart';

void main() {
  testWidgets('the light theme builds without throwing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox()),
    );

    expect(find.byType(SizedBox), findsOneWidget);
  });

  group('AppTheme.light', () {
    test('is light and uses Inter as the default family', () {
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.light.textTheme.bodyLarge?.fontFamily, 'Inter');
      // bodyLarge's fontFamily is hardcoded in AppTypography itself, so the
      // assertion above would pass even if ThemeData's own `fontFamily:`
      // were removed. labelLarge is not overridden in textTheme below, so
      // this only passes if ThemeData's default fontFamily is actually
      // wired through.
      expect(AppTheme.light.textTheme.labelLarge?.fontFamily, 'Inter');
    });

    test('wires the typography scale into textTheme', () {
      final t = AppTheme.light.textTheme;
      expect(t.displayLarge?.fontSize, AppTypography.displayLarge.fontSize);
      expect(t.bodyMedium?.fontSize, AppTypography.bodyMedium.fontSize);
      expect(t.labelSmall?.fontSize, AppTypography.labelSmall.fontSize);
    });

    test('wires component themes so screens need no local styling', () {
      expect(AppTheme.light.elevatedButtonTheme.style, isNotNull);
      expect(AppTheme.light.outlinedButtonTheme.style, isNotNull);
      expect(AppTheme.light.inputDecorationTheme.filled, isTrue);
      expect(
        AppTheme.light.inputDecorationTheme.fillColor,
        AppColors.surfaceSubtle,
      );
      expect(AppTheme.light.scaffoldBackgroundColor, AppColors.background);
    });
  });
}
