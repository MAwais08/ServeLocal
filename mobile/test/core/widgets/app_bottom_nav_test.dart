import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_bottom_nav.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(bottomNavigationBar: child));

void main() {
  testWidgets('renders all four tabs', (tester) async {
    await tester.pumpWidget(_host(AppBottomNav(
      current: AppBottomNavTab.home,
      onSelect: (_) {},
    )));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
  });

  testWidgets('tapping a tab reports it', (tester) async {
    AppBottomNavTab? selected;
    await tester.pumpWidget(_host(AppBottomNav(
      current: AppBottomNavTab.home,
      onSelect: (t) => selected = t,
    )));

    await tester.tap(find.text('Explore'));
    expect(selected, AppBottomNavTab.explore);
  });
}
