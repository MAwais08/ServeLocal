import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/my_bookings_screen.dart';
import 'package:servlocal/state/app_state.dart';

import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

Widget _buildTestWidget() {
  final pro = Pro(
    id: 'w1',
    name: 'Marcus Johnson',
    initials: 'MJ',
    gradient: SL.avatarTeal,
    trade: 'Plumber',
    rating: '4.9',
    reviews: '12',
    distance: '2.5 mi',
    response: '< 2 hrs',
    price: '\$75',
    bio: 'Master Plumber',
  );
  final testBookings = [
    Booking(
      id: 'b1',
      ref: '#SL-2026-4890',
      pro: pro,
      service: 'Shower valve repair',
      dateLabel: 'Tue, May 26',
      timeLabel: '9:00 AM',
      address: '142 Market St, San Francisco',
      total: 170,
      status: BookingStatus.confirmed,
    ),
    Booking(
      id: 'b2',
      ref: '#SL-2026-4885',
      pro: pro,
      service: 'Bathroom faucet leak',
      dateLabel: 'Thu, May 28',
      timeLabel: '2:00 PM',
      address: '88 Pine Ave, San Francisco',
      total: 130,
      status: BookingStatus.past,
    ),
  ];

  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => BookingController(initialBookings: testBookings)),
      ChangeNotifierProvider(create: (_) => JobController()),
    ],
    child: const MaterialApp(home: MyBookingsScreen()),
  );
}

void main() {
  // NOTE: b1 is BookingStatus.confirmed, which now renders an SLStatusStepper
  // at a non-final stage. Its active-stage dot animates via
  // `.animate(onPlay: (c) => c.repeat(reverse: true))` (see
  // mobile/lib/widgets/status_stepper.dart), which never settles — the same
  // reason mobile/test/widgets/status_stepper_test.dart avoids pumpAndSettle
  // for a non-final stage. So tests that render the Upcoming tab use a bounded
  // `pump` instead of `pumpAndSettle` to let the one-shot entrance animations
  // finish without waiting forever on the stepper's infinite pulse.
  testWidgets('MyBookingsScreen shows seeded upcoming bookings after the loading skeleton', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('My bookings'), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsOneWidget);
  });

  testWidgets('MyBookingsScreen switches to Past tab and shows past bookings', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.textContaining('Past'));
    await tester.pumpAndSettle();

    expect(find.textContaining('cash paid'), findsWidgets);
  });

  testWidgets('an upcoming confirmed booking card shows the status stepper', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SLStatusStepper), findsOneWidget);
  });
}
