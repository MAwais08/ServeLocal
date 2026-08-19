import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/worker_jobs_screen.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

/// Returns its seeded bookings only from fetchBookings() — i.e. only once
/// BookingController.loadBookings() (triggered by WorkerJobsScreen.initState's
/// post-frame callback) actually resolves, not synchronously at construction
/// time the way `initialBookings` would. This is what lets a test genuinely
/// reproduce the async "build #1 sees 0, a later build sees N" transition the
/// confetti-gating logic depends on.
class _FakeBookingService extends BookingService {
  _FakeBookingService(this.mockBookingsToReturn);
  final List<Booking> mockBookingsToReturn;

  @override
  Future<List<Booking>> fetchBookings() async => mockBookingsToReturn;
}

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

// A booking that's already in the worker's completed history before the
// screen ever mounts — used to prove confetti doesn't fire just because
// loadBookings() reveals pre-existing history on a normal screen visit.
Booking _completedBooking() => Booking(
      id: 'bk-test-02',
      ref: 'BK-#TEST02',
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
      service: 'Bathroom Faucet Repair',
      dateLabel: '7/20/2026',
      timeLabel: '10:00 AM',
      address: '88 Pine Ave',
      total: 120,
      status: BookingStatus.past,
      clientName: 'Diane Cooper',
      clientInitials: 'DC',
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
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookingController>.value(value: bookingController),
          ChangeNotifierProvider<JobController>(create: (_) => JobController()),
        ],
        child: const MaterialApp(home: WorkerJobsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SLStatusStepper), findsOneWidget);
  });

  testWidgets('confetti does not fire just because a normal load reveals pre-existing completed-job history',
      (tester) async {
    // initialBookings is deliberately empty: build #1 (the synchronous build
    // right after pumpWidget, before loadBookings() resolves) must genuinely
    // see completed.length == 0. The completed booking only becomes visible
    // later, via the fake service's fetchBookings() resolving asynchronously
    // — the exact 0-then-N transition the bug fired confetti on.
    final bookingController = BookingController(
      bookingService: _FakeBookingService([_completedBooking()]),
      initialBookings: [],
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookingController>.value(value: bookingController),
          ChangeNotifierProvider<JobController>(create: (_) => JobController()),
        ],
        child: const MaterialApp(home: WorkerJobsScreen()),
      ),
    );
    // Not pumpAndSettle: if confetti ever starts playing, its particle
    // animation is driven by real DateTime.now() deltas rather than the
    // test's virtual pump clock (see the confetti package's
    // _animationListener), so it never reports "settled" within a bounded
    // number of pumps once started — pumpAndSettle would time out instead of
    // failing cleanly on the assertion below. Bounded pumps give the async
    // loadBookings() call (and any postFrameCallback-scheduled confetti
    // play()) time to run without waiting on that.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));

    // Sanity check that the async fetch actually landed the completed booking
    // — otherwise this test would trivially pass by never exercising the 0->N
    // transition at all.
    expect(bookingController.hasLoadedBookings, isTrue);
    expect(bookingController.bookings.length, 1);

    final confettiWidget = tester.widget<ConfettiWidget>(find.byType(ConfettiWidget));
    expect(confettiWidget.confettiController.state, isNot(ConfettiControllerState.playing));
  });
}
