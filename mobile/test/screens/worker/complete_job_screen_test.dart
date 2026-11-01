import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/complete_job_screen.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

/// Local stand-in for the removed `MockData.marcus`. Ratings are an honest zero
/// — `CompleteJobScreen` shows the client's info and rating, never the pro's
/// star count, so no fabricated number is needed here.
Pro _marcus() => const Pro(
      id: 'w-marcus',
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: SL.avatarTeal,
      trade: 'Master Plumber',
      rating: '0.0',
      reviews: '0 reviews',
      distance: '1.2 mi',
      response: '< 30 min',
      price: r'$75',
      bio: '10+ years fixing pipes across the Bay Area.',
    );

class _OkCompleteService extends BookingService {
  @override
  Future<Booking> completeBooking(String bookingId, double finalAmount) async =>
      Booking.fromJson({'id': bookingId, 'status': 'COMPLETED'});

  @override
  Future<Map<String, dynamic>> submitWorkerReview(String bookingId,
          {required int rating, List<String> tags = const [], String? comment}) async =>
      {};
}

void main() {
  testWidgets('CompleteJobScreen renders correctly and submits worker review', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = SessionState();
    final bookingCtl = BookingController(bookingService: _OkCompleteService());
    final booking = Booking(
      id: 'bk-101',
      ref: '#SL-101',
      pro: _marcus(),
      service: 'Kitchen sink leak repair',
      dateLabel: 'May 26',
      timeLabel: '10:00 AM',
      address: '123 Main St',
      total: r'$170',
      status: BookingStatus.confirmed,
      clientName: 'Jenna Torres',
      clientInitials: 'JT',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionState>.value(value: session),
          ChangeNotifierProvider<BookingController>.value(value: bookingCtl),
        ],
        child: MaterialApp(
          initialRoute: '/complete-job',
          onGenerateRoute: (settings) {
            return MaterialPageRoute(
              settings: RouteSettings(name: '/complete-job', arguments: booking),
              builder: (context) => const CompleteJobScreen(),
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Complete job'), findsOneWidget);
    expect(find.text('AMOUNT CHARGED'), findsOneWidget);
    expect(find.text(r'$170'), findsOneWidget);
    expect(find.text('Cash received from client'), findsOneWidget);
    expect(find.text('Rate your client'), findsOneWidget);
    expect(find.text('✓ Complete & Submit'), findsOneWidget);

    // Tap cash received and rate client (unbiased defaults start unticked and 0 stars)
    await tester.tap(find.text('Cash received from client'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_rounded).last);
    await tester.pumpAndSettle();

    // Tap submit button
    await tester.tap(find.text('✓ Complete & Submit'));
    await tester.pumpAndSettle();

    expect(booking.workerReviewed, isTrue);
    expect(booking.status, equals(BookingStatus.awaitingClientReview));
  });
}
