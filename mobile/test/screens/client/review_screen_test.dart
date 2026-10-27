import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/client/review_screen.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

/// Local stand-in for the removed `MockData.marcus`. Ratings are an honest zero
/// — `ReviewScreen` renders only the pro's name/trade/initials, never a star
/// count, so no fabricated number is needed to exercise this screen.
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

class _FakeBookingService extends BookingService {
  @override
  Future<Map<String, dynamic>> submitReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    return {'id': 'rev-1', 'bookingId': bookingId, 'rating': rating};
  }
}

void main() {
  testWidgets('ReviewScreen renders header, rating surface, chips, and submits review', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = SessionState();
    final bookingCtl = BookingController(bookingService: _FakeBookingService());
    final booking = Booking(
      id: 'bk-102',
      ref: '#SL-102',
      pro: _marcus(),
      service: 'Kitchen sink leak repair',
      dateLabel: 'May 26',
      timeLabel: '10:00 AM',
      address: '123 Main St',
      total: r'$170',
      status: BookingStatus.awaitingClientReview,
      clientName: 'Jenna Torres',
      clientInitials: 'JT',
    );

    bookingCtl.select(booking);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionState>.value(value: session),
          ChangeNotifierProvider<BookingController>.value(value: bookingCtl),
          ChangeNotifierProvider<JobController>(create: (_) => JobController()),
        ],
        child: const MaterialApp(
          home: ReviewScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Receipt & Review'), findsOneWidget);
    expect(find.text('Marcus Johnson'), findsOneWidget);
    expect(find.text('How was your experience with Marcus?'), findsOneWidget);
    expect(find.text('Tap stars to rate'), findsOneWidget);

    // Tap 5 stars
    await tester.tap(find.byIcon(Icons.star_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('Great job!'), findsOneWidget);
    expect(find.text('What stood out most?'), findsOneWidget);
    expect(find.text('Write a Review'), findsOneWidget);
    expect(find.text('0/500 chars'), findsOneWidget);
    expect(find.text('Submit Review'), findsOneWidget);

    // Enter review text and check character counter
    final textField = find.byType(TextField);
    expect(textField, findsOneWidget);
    await tester.enterText(textField, 'Great work!');
    await tester.pumpAndSettle();

    expect(find.text('11/500 chars'), findsOneWidget);

    // Tap submit button
    await tester.tap(find.text('Submit Review'));
    await tester.pumpAndSettle();

    expect(booking.reviewed, isTrue);
    expect(booking.status, equals(BookingStatus.past));
  });
}
