import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/my_bookings_screen.dart';
import 'package:servlocal/state/app_state.dart';

import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/theme.dart';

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
  testWidgets('MyBookingsScreen shows seeded upcoming bookings after the loading skeleton', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.text('My bookings'), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsOneWidget);
  });

  testWidgets('MyBookingsScreen switches to Past tab and shows past bookings', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Past'));
    await tester.pumpAndSettle();

    expect(find.textContaining('cash paid'), findsWidgets);
  });
}
