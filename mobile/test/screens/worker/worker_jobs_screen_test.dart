import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/worker_jobs_screen.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

Booking _confirmedBooking() => Booking(
      id: 'bk-test-01',
      ref: 'BK-#TEST01',
      pro: Pro(
        id: 'pro-1',
        name: 'Marcus Johnson',
        initials: 'MJ',
        gradient: SL.avatarTeal,
        trade: 'Plumbing',
        rating: '4.9',
        reviews: '12 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: r'$95',
        bio: 'Licensed Master Plumber',
      ),
      service: 'Kitchen Deep Clean',
      dateLabel: '8/10/2026',
      timeLabel: '2:00 PM',
      address: '142 Market St',
      total: 95,
      status: BookingStatus.confirmed,
      clientName: 'Sarah Jenkins',
      clientInitials: 'SJ',
    );

void main() {
  // NOTE: the seeded booking is BookingStatus.confirmed, which renders an
  // SLStatusStepper at a non-final stage. Its active-stage dot animates via
  // `.animate(onPlay: (c) => c.repeat(reverse: true))` (see
  // mobile/lib/widgets/status_stepper.dart), which never settles — the same
  // reason mobile/test/screens/client/my_bookings_screen_test.dart avoids
  // pumpAndSettle for a non-final stage. So this uses a bounded pump instead,
  // long enough for the staggered card entrance to finish without waiting
  // forever on the stepper's infinite pulse.
  testWidgets('a confirmed job card shows the status stepper', (tester) async {
    final bookingController = BookingController(initialBookings: [_confirmedBooking()]);

    await tester.pumpWidget(
      ChangeNotifierProvider<BookingController>.value(
        value: bookingController,
        child: const MaterialApp(home: WorkerJobsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SLStatusStepper), findsOneWidget);
  });
}
