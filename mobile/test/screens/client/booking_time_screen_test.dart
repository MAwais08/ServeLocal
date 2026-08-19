import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_time_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingTimeScreen renders dynamic dates, time slots, and minimum-notice banner', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final bookingCtl = BookingController();
    await tester.pumpWidget(
      ChangeNotifierProvider<BookingController>.value(
        value: bookingCtl,
        child: const MaterialApp(
          home: BookingTimeScreen(),
        ),
      ),
    );

    expect(find.text('Select a Date'), findsOneWidget);
    expect(find.text('Available Time Slots'), findsOneWidget);
    expect(find.text('More'), findsOneWidget); // trailing calendar chip
    expect(find.text('Choose Custom Time'), findsOneWidget);
    expect(find.textContaining('notice needed'), findsOneWidget);
  });

  testWidgets('BookingTimeScreen opens custom calendar modal', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final bookingCtl = BookingController();
    await tester.pumpWidget(
      ChangeNotifierProvider<BookingController>.value(
        value: bookingCtl,
        child: const MaterialApp(
          home: BookingTimeScreen(),
        ),
      ),
    );

    expect(find.byIcon(Icons.close_rounded), findsNothing);

    // The calendar chip is the last item in a horizontally-scrolling date
    // strip — scroll it into view before tapping.
    await tester.ensureVisible(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    // The date-picker sheet is a rounded-top white sheet with its own close
    // (×) affordance and day grid — a reliable signal it actually opened,
    // since its heading text ("Select a Date") duplicates the card title
    // already on the screen behind it.
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byType(GridView), findsOneWidget);
  });

  testWidgets('BookingTimeScreen opens custom time sheet and sets time', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final bookingCtl = BookingController();
    await tester.pumpWidget(
      ChangeNotifierProvider<BookingController>.value(
        value: bookingCtl,
        child: const MaterialApp(
          home: BookingTimeScreen(),
        ),
      ),
    );
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await tester.tap(find.text('${tomorrow.day}'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose Custom Time'));
    await tester.pumpAndSettle();

    expect(find.text('Custom Time'), findsOneWidget); // sheet heading (exact — no emoji prefix)

    final confirmFinder = find.byWidgetPredicate(
      (w) => w is Text && w.data != null && w.data!.startsWith('Set Time — '),
    );
    expect(confirmFinder, findsOneWidget);
    final confirmedTime = (tester.widget<Text>(confirmFinder).data!).substring('Set Time — '.length);

    await tester.tap(confirmFinder);
    await tester.pumpAndSettle();

    expect(find.text('Custom Time: $confirmedTime'), findsOneWidget);
  });
}
