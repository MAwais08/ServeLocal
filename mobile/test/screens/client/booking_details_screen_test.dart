import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/booking_details_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('BookingDetailsScreen validates the address field then advances to the issue section',
      (tester) async {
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
    // All 4 accordion section titles render up front — done/locked rows show
    // `title`, and the one active section's card shows it too.
    expect(find.text('Service address'), findsOneWidget);
    expect(find.text("What's the issue?"), findsOneWidget);
    expect(find.text('Photos & description'), findsOneWidget);

    // Section 1 (address) starts active with a pre-filled placeholder —
    // clear it down to something too short and confirm it's rejected.
    final addressField = find.byType(TextFormField).first;
    await tester.enterText(addressField, 'NY');
    await tester.tap(find.text('Confirm Address'));
    await tester.pump();
    expect(find.text('Enter a valid address (at least 5 characters)'), findsOneWidget);

    // A valid address advances the accordion to section 2 (issue).
    await tester.enterText(addressField, '142 Market St, San Francisco');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Address'));
    await tester.pumpAndSettle();

    // Section 2 is now the active card — its suggestion chips are visible.
    await tester.tap(find.text('Emergency Repair'));
    await tester.pump();
    expect(find.text('Emergency Repair'), findsWidgets);
  });
}
