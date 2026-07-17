import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_spacing.dart';

void main() {
  test('AppSpacing is a 4pt grid', () {
    expect(AppSpacing.xs, 4);
    expect(AppSpacing.sm, 8);
    expect(AppSpacing.md, 12);
    expect(AppSpacing.lg, 16);
    expect(AppSpacing.xl, 20);
    expect(AppSpacing.xxl, 24);
    expect(AppSpacing.xxxl, 32);
  });

  test('AppRadius keeps the design literal values', () {
    expect(AppRadius.sm, 6);
    expect(AppRadius.md, 12);
    expect(AppRadius.card, 14);
    expect(AppRadius.lg, 16);
    expect(AppRadius.pill, 99);
  });

  test('AppShadows.card matches the design card shadow', () {
    final shadow = AppShadows.card.single;
    expect(shadow.blurRadius, 8);
    expect(shadow.offset.dy, 2);
  });

  test('AppShadows.tealGlow carries the design negative spread', () {
    final glow = AppShadows.tealGlow.single;
    expect(glow.blurRadius, 24);
    expect(glow.spreadRadius, -8);
    expect(glow.offset.dy, 10);
  });
}
