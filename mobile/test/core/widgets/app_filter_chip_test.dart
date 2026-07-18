import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_filter_chip.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its label and fires onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      AppFilterChip(label: 'Plumbing', onTap: () => taps++),
    ));

    expect(find.text('Plumbing'), findsOneWidget);
    await tester.tap(find.text('Plumbing'));
    expect(taps, 1);
  });

  testWidgets('selected uses the teal fill, teal border, and onPrimary text',
      (tester) async {
    await tester.pumpWidget(_host(
      const AppFilterChip(label: 'Plumbing', selected: true),
    ));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.teal);
    expect(decoration.border!.top.color, AppColors.teal);

    final label = tester.widget<Text>(find.text('Plumbing'));
    expect(label.style?.color, AppColors.onPrimary);
  });

  testWidgets(
      'unselected uses the surface fill, border color, and textSecondary text',
      (tester) async {
    await tester.pumpWidget(_host(const AppFilterChip(label: 'Plumbing')));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.surface);
    expect(decoration.border!.top.color, AppColors.border);

    final label = tester.widget<Text>(find.text('Plumbing'));
    expect(label.style?.color, AppColors.textSecondary);
  });
}
