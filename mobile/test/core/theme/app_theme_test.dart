import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';

void main() {
  testWidgets('the light theme builds without throwing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox()),
    );

    expect(find.byType(SizedBox), findsOneWidget);
  });

  test('AppTheme exposes only a light theme', () {
    expect(AppTheme.light.brightness, Brightness.light);
  });
}
