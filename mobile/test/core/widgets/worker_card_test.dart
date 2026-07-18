import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/worker_card.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders name, trade, rating, distance and price',
      (tester) async {
    await tester.pumpWidget(_host(const WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      rating: 4.9,
      reviewCount: 127,
      distance: '1.2 mi',
      price: r'$75 visit fee',
    )));

    expect(find.text('Marcus Johnson'), findsOneWidget);
    expect(find.text('Master Plumber'), findsOneWidget);
    expect(find.textContaining('4.9'), findsOneWidget);
    expect(find.textContaining('127'), findsOneWidget);
    expect(find.text('1.2 mi'), findsOneWidget);
    expect(find.text(r'$75 visit fee'), findsOneWidget);
  });

  testWidgets('isVerified shows the Verified pill', (tester) async {
    await tester.pumpWidget(_host(const WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      isVerified: true,
    )));

    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets('omits the Verified pill when isVerified is false',
      (tester) async {
    await tester.pumpWidget(_host(const WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
    )));

    expect(find.text('Verified'), findsNothing);
  });

  testWidgets('onTap fires', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(WorkerCard(
      name: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      onTap: () => taps++,
    )));

    await tester.tap(find.text('Marcus Johnson'));
    expect(taps, 1);
  });
}
