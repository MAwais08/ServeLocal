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

  testWidgets('selected uses the teal fill', (tester) async {
    await tester.pumpWidget(_host(
      const AppFilterChip(label: 'Plumbing', selected: true),
    ));

    final container = tester.widget<Container>(find.byType(Container));
    expect((container.decoration! as BoxDecoration).color, AppColors.teal);
  });

  testWidgets('unselected uses the surface fill', (tester) async {
    await tester.pumpWidget(_host(const AppFilterChip(label: 'Plumbing')));

    final container = tester.widget<Container>(find.byType(Container));
    expect((container.decoration! as BoxDecoration).color, AppColors.surface);
  });
}
