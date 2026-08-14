import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/client/bookings_screen.dart';
import 'package:servlocal/state/app_state.dart';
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
  ];

  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => BookingController(initialBookings: testBookings)),
      ChangeNotifierProvider(create: (_) => JobController()),
    ],
    child: const MaterialApp(home: BookingsScreen()),
  );
}

void main() {
  testWidgets('BookingsScreen opens on the Bookings segment showing seeded bookings', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("Everything you've booked or posted, in one place"), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsOneWidget);
  });

  testWidgets('tapping Job Posts segment switches to the job posts empty state', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Job Posts'));
    await tester.pumpAndSettle();

    expect(find.text('No job posts in this status'), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsNothing);
  });
}
