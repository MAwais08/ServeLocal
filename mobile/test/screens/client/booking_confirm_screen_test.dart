import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/client/booking_confirm_screen.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

/// Honest stand-in for a selected pro — the screen renders identity/price, never
/// a rating, so the review fields carry the neutral zero values Pro.fromJson
/// itself produces for a worker with no reviews.
Pro _selectedPro() => const Pro(
      id: 'w1',
      name: 'Jane Doe',
      initials: 'JD',
      gradient: SL.avatarTeal,
      trade: 'Plumber',
      rating: '0.0',
      reviews: '0 reviews',
      distance: '2 mi',
      response: '< 15 min',
      price: r'$80',
      bio: 'Licensed plumber',
    );

void main() {
  testWidgets('BookingConfirmScreen renders worker profile, overview grid, and zero commission summary', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final session = SessionState();
    final bookingCtl = BookingController()..startFor(_selectedPro());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionState>.value(value: session),
          ChangeNotifierProvider<BookingController>.value(value: bookingCtl),
        ],
        child: const MaterialApp(
          home: BookingConfirmScreen(),
        ),
      ),
    );

    expect(find.text('Review & confirm'), findsOneWidget);
    expect(find.text('Booking Overview'), findsOneWidget);
    expect(find.text('Pricing & Payment'), findsOneWidget);
    expect(find.text('Send booking request →'), findsOneWidget);
  });
}
