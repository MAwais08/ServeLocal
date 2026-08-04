import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

Booking _booking({required BookingStatus status, DateTime? scheduledAt}) => Booking(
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
      status: status,
      scheduledAt: scheduledAt,
    );

void main() {
  group('bookingStepperStage', () {
    test('pending maps to stage 0', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.pending)), 0);
    });

    test('proposed maps to stage 1', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.proposed)), 1);
    });

    test('confirmed with a future scheduledAt maps to stage 1', () {
      final future = DateTime.now().add(const Duration(days: 1));
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed, scheduledAt: future)), 1);
    });

    test('confirmed with a past scheduledAt maps to stage 2 (in progress)', () {
      final past = DateTime.now().subtract(const Duration(hours: 1));
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed, scheduledAt: past)), 2);
    });

    test('confirmed with no scheduledAt falls back to stage 1', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed)), 1);
    });

    test('awaitingClientReview maps to stage 3', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.awaitingClientReview)), 3);
    });

    test('past (genuinely completed) maps to stage 3', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.past)), 3);
    });

    test('declined (covers both declined requests and cancelled bookings) returns null', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.declined)), isNull);
    });
  });

  testWidgets('SLStatusStepper renders all 4 stage labels', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SLStatusStepper(currentStage: 1)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 10)); // Allow flutter_animate's kickoff timer to fire

    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('SLStatusStepper at final stage (3) does not pulse the Done dot', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SLStatusStepper(currentStage: 3)),
      ),
    );

    // At stage 3 (Done), there should be no Animate widgets (the final dot should not animate)
    expect(find.byType(Animate), findsNothing);

    // But all labels should still render
    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });
}
