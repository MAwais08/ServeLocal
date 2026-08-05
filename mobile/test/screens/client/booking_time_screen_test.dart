import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_time_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingTimeScreen renders dynamic dates and time slots', (tester) async {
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
  });
}
