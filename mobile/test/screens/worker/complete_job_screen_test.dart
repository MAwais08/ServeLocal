import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/complete_job_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('CompleteJobScreen renders correctly and submits worker review', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = SessionState();
    final bookingCtl = BookingController();
    final booking = Booking(
      id: 'bk-101',
      ref: '#SL-101',
      pro: MockData.marcus,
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

    // Tap submit button
    await tester.tap(find.text('✓ Complete & Submit'));
    await tester.pumpAndSettle();

    expect(booking.workerReviewed, isTrue);
    expect(booking.status, equals(BookingStatus.awaitingClientReview));
  });
}
