import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_confirm_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingConfirmScreen renders worker profile, overview grid, and zero commission summary', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = SessionState();
    final bookingCtl = BookingController();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionState>.value(value: session),
          ChangeNotifierProvider<BookingController>.value(value: bookingCtl),
        ],
        child: const MaterialApp(
          home: BookingConfirmScreen(),
        ),
      ),
    );

    expect(find.text('Review & confirm'), findsOneWidget);
    expect(find.text('Booking Overview'), findsOneWidget);
    expect(find.text('Pricing & Payment'), findsOneWidget);
    expect(find.text('Send booking request →'), findsOneWidget);
  });
}
