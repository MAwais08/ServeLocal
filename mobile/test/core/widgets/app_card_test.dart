import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_card.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its child', (tester) async {
    await tester.pumpWidget(_host(const AppCard(child: Text('Hello'))));
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('onTap fires when provided', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(
      AppCard(onTap: () => taps++, child: const Text('Tap me')),
    ));

    await tester.tap(find.text('Tap me'));
    expect(taps, 1);
  });
}
