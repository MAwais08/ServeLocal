import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/worker_dashboard_screen.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

/// The dashboard's "This week" strip is built from the worker's real bookings by
/// `_weeklyBookings`: an empty week says so, and a week with bookings on N distinct
/// days reports N bookings (a dot under each day).

class _FakeBookingService extends BookingService {
  _FakeBookingService(this.result);
  final List<Booking> result;

  @override
  Future<List<Booking>> fetchBookings() async => result;
}

Pro _pro() => Pro(
      id: 'pro-1',
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: SL.avatarTeal,
      trade: 'Plumbing',
      rating: '0.0',
      reviews: '0 reviews',
      distance: '2.5 mi',
      response: '< 2 hrs',
      price: r'$95',
      bio: 'Licensed Master Plumber',
    );

Booking _bookingOn(DateTime when, String id) => Booking(
      id: id,
      ref: 'BK-#${id.toUpperCase()}',
      pro: _pro(),
      service: 'Kitchen Deep Clean',
      dateLabel: '-',
      timeLabel: '-',
      address: '142 Market St',
      total: 95,
      status: BookingStatus.past,
      scheduledAt: when,
    );

Widget _harness(BookingController booking) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<BookingController>.value(value: booking),
      ChangeNotifierProvider<SessionState>(create: (_) => SessionState()),
      ChangeNotifierProvider<SignupController>(create: (_) => SignupController()),
      ChangeNotifierProvider<ReviewController>(create: (_) => ReviewController()),
      ChangeNotifierProvider<JobController>(create: (_) => JobController()),
      ChangeNotifierProvider<CalendarController>(create: (_) => CalendarController()),
      ChangeNotifierProvider<ChatController>(create: (_) => ChatController()),
    ],
    child: const MaterialApp(home: WorkerDashboardScreen()),
  );
}

void main() {
  testWidgets('an empty week says nothing is booked and does not throw', (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final booking = BookingController(
      bookingService: _FakeBookingService(const []),
      initialBookings: [],
    );

    await tester.pumpWidget(_harness(booking));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);

    // No bookings this week: a plain empty state, never fake bars.
    expect(find.text('Nothing booked yet'), findsOneWidget);
  });

  testWidgets('bookings on two distinct days this week are counted',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Two different calendar days, both inside the trailing 7-day window the
    // dashboard charts (days 1 and 3 stay in range even if the clock is near
    // midnight when the suite runs).
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1), 12);
    final b1 = _bookingOn(monday, 'aaa111');
    final b2 = _bookingOn(monday.add(const Duration(days: 2)), 'bbb222');

    final booking = BookingController(
      bookingService: _FakeBookingService([b1, b2]),
      initialBookings: [b1, b2],
    );

    await tester.pumpWidget(_harness(booking));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);

    expect(find.text('2 bookings'), findsOneWidget);
  });
}
