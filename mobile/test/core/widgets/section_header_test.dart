import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/section_header.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders the title alone when no action is given',
      (tester) async {
    await tester.pumpWidget(_host(const SectionHeader(title: 'Categories')));

    expect(find.text('Categories'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);

    final title = tester.widget<Text>(find.text('Categories'));
    expect(title.style, AppTypography.titleLarge);
  });

  testWidgets('renders the action and fires onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(SectionHeader(
      title: 'Top Rated Near You',
      actionLabel: 'See all',
      onAction: () => taps++,
    )));

    expect(find.text('See all'), findsOneWidget);

    final action = tester.widget<Text>(find.text('See all'));
    expect(action.style?.color, AppColors.teal);
    expect(action.style?.fontWeight, FontWeight.w700);

    await tester.tap(find.text('See all'));
    expect(taps, 1);
  });
}
