import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_details_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingDetailsScreen validates form fields and populates issue hints', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final bookingCtl = BookingController();
    final addressCtl = AddressController();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookingController>.value(value: bookingCtl),
          ChangeNotifierProvider<AddressController>.value(value: addressCtl),
        ],
        child: const MaterialApp(
          home: BookingDetailsScreen(),
        ),
      ),
    );

    expect(find.text('Job details'), findsOneWidget);
    expect(find.text('Service Address'), findsOneWidget);
    expect(find.text("What's the issue?"), findsOneWidget);
    expect(find.text('Problem Photos (Optional)'), findsOneWidget);
    expect(find.text('Describe the issue'), findsOneWidget);

    // Test hint suggestion tap
    await tester.tap(find.text('Emergency Repair'));
    await tester.pump();
    expect(find.text('Emergency Repair'), findsWidgets);

    // Test validation on empty address
    final addressFinder = find.byType(TextFormField).first;
    await tester.enterText(addressFinder, '');
    await tester.tap(find.text('Review Booking →'));
    await tester.pumpAndSettle();
    expect(find.text('Service address is required'), findsOneWidget);
  });
}
