import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/my_bookings_screen.dart';
import 'package:servlocal/state/app_state.dart';

Widget _buildTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => JobController()),
    ],
    child: const MaterialApp(home: MyBookingsScreen()),
  );
}

void main() {
  testWidgets('MyBookingsScreen shows seeded upcoming bookings after the loading skeleton', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.text('My bookings'), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsOneWidget);
  });

  testWidgets('MyBookingsScreen switches to Posted Jobs tab and shows seeded posts', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Posted Jobs'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kitchen sink leak repair'), findsOneWidget);
  });
}
