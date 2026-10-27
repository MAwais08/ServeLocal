import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/common.dart';

class _MockPhase6BookingService extends BookingService {
  String? lastBookingIdStarted;
  String? lastWorkerAvailabilityRequested;

  @override
  Future<Booking> startBooking(String bookingId) async {
    lastBookingIdStarted = bookingId;
    return Booking(
      id: bookingId,
      ref: 'BK-100',
      pro: const Pro(
        id: 'w-1',
        name: 'Worker One',
        initials: 'WO',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '5.0',
        reviews: '5',
        distance: '2 mi',
        response: '1 hr',
        price: r'$75',
        bio: 'Bio',
      ),
      service: 'Drain Unclog',
      dateLabel: 'Today',
      timeLabel: '10:00 AM',
      address: '456 Market St',
      total: '75',
      status: BookingStatus.inProgress,
    );
  }

  @override
  Future<WorkerAvailability> getWorkerAvailability(String workerId, String dateYmd) async {
    lastWorkerAvailabilityRequested = workerId;
    return const WorkerAvailability(slots: ['10:00', '11:00', '14:00']);
  }
}

void main() {
  group('Phase 6 Flow Unit Tests', () {
    test('BookingDraft throws if address is missing on submit', () async {
      final service = _MockPhase6BookingService();
      final controller = BookingController(bookingService: service, initialBookings: []);
      const pro = Pro(
        id: 'w-1',
        name: 'Worker One',
        initials: 'WO',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '5.0',
        reviews: '5',
        distance: '2 mi',
        response: '1 hr',
        price: r'$75',
        bio: 'Bio',
      );

      final draft = BookingDraft(pro: pro)
        ..description = 'Fix kitchen pipe'
        ..address = ''; // empty address

      expect(
        () => controller.submitBooking(draft, clientName: 'Alice'),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('An address is required to book a service.'),
        )),
      );
    });

    test('Booking.fromJson maps Phase 6 backend fields accurately', () {
      final json = {
        'id': 'bk-999',
        'ref': 'BK-REF999',
        'service': 'Electrical Troubleshooting',
        'address': '789 Mission St',
        'finalAmount': 120.0,
        'status': 'ACCEPTED',
        'issueType': 'EMERGENCY',
        'accessNotes': 'Gate code 4321',
        'timeZone': 'America/New_York',
        'cancelledBy': 'CLIENT',
        'photoUrl': 'https://s3.example.com/photo.jpg',
        'gigId': 'gig-123',
        'worker': {
          'id': 'w-9',
          'user': {
            'fullName': 'Bob Sparks',
            'phone': '+15551234567',
          },
        },
      };

      final booking = Booking.fromJson(json);
      expect(booking.id, 'bk-999');
      expect(booking.issueType, 'EMERGENCY');
      expect(booking.accessNotes, 'Gate code 4321');
      expect(booking.timeZone, 'America/New_York');
      expect(booking.cancelledBy, 'CLIENT');
      expect(booking.photoUrl, 'https://s3.example.com/photo.jpg');
      expect(booking.gigId, 'gig-123');
    });

    test('formatBookingTimeInZone formats ISO time with timezone name', () {
      final formatted = formatBookingTimeInZone('10:30 AM', 'America/New_York');
      expect(formatted, equals('10:30 AM ET'));
    });

    test('BookingController.startJob calls startBooking API and sets inProgress status', () async {
      final service = _MockPhase6BookingService();
      const pro = Pro(
        id: 'w-1',
        name: 'Worker One',
        initials: 'WO',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '5.0',
        reviews: '5',
        distance: '2 mi',
        response: '1 hr',
        price: r'$75',
        bio: 'Bio',
      );

      final booking = Booking(
        id: 'bk-start-1',
        ref: 'BK-100',
        pro: pro,
        service: 'Drain Unclog',
        dateLabel: 'Today',
        timeLabel: '10:00 AM',
        address: '456 Market St',
        total: '75',
        status: BookingStatus.confirmed,
      );

      final controller = BookingController(bookingService: service, initialBookings: [booking]);
      await controller.startJob(booking);

      expect(service.lastBookingIdStarted, 'bk-start-1');
      expect(controller.bookings.first.status, BookingStatus.inProgress);
    });

    test('SLStatusBadge.declined supports custom label for cancelledBy', () {
      final badgeClient = SLStatusBadge.declined(customLabel: 'Cancelled by you');
      expect(badgeClient.label, 'Cancelled by you');

      final badgeWorker = SLStatusBadge.declined(customLabel: 'Declined by pro');
      expect(badgeWorker.label, 'Declined by pro');
    });
  });
}
