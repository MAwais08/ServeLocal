import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_time_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingTimeScreen renders dynamic dates, time slots, and schedule summary card', (tester) async {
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
    expect(find.text('Pick Date 📅'), findsOneWidget);
    expect(find.text('Custom Time 🕒'), findsOneWidget);
    expect(find.text('Selected Schedule'), findsOneWidget);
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

    await tester.tap(find.text('Pick Date 📅'));
    await tester.pumpAndSettle();

    expect(find.text('Select Booking Date'), findsOneWidget);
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

    await tester.tap(find.text('Custom Time 🕒'));
    await tester.pumpAndSettle();

    expect(find.text('Select Preferred Time'), findsOneWidget);
    expect(find.text('Select Hour'), findsOneWidget);

    await tester.tap(find.text('Set Custom Time (9:00 AM)'));
    await tester.pumpAndSettle();

    expect(find.text('Custom Time: 9:00 AM'), findsOneWidget);
  });
}

