import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/booking_service.dart';

class FakeApiClient extends ApiClient {
  dynamic mockResponse;
  FakeApiClient(this.mockResponse);

  @override
  Future<dynamic> get(String path) async => mockResponse;

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async => mockResponse;
}

void main() {
  test('Booking.fromJson parses backend JSON payload correctly', () {
    final json = {
      'id': 'b1234567-89ab-cdef-0123-456789abcdef',
      'clientId': 'client-1',
      'workerId': 'worker-1',
      'scheduledAt': '2026-08-01T10:00:00.000Z',
      'address': '123 Main St, San Francisco',
      'description': 'Plumbing Inspection & Repair',
      'status': 'PENDING',
      'finalAmount': '75.00',
      'cashConfirmed': false,
      'createdAt': '2026-07-31T12:00:00.000Z',
      'updatedAt': '2026-07-31T12:00:00.000Z',
      'worker': {
        'id': 'worker-1',
        'fullName': 'Marcus Johnson',
        'avatarUrl': null,
        'phone': '+15555550123',
        'trade': 'Plumbing',
        'visitFee': '50.00',
      }
    };

    final booking = Booking.fromJson(json);

    expect(booking.id, 'b1234567-89ab-cdef-0123-456789abcdef');
    expect(booking.service, 'Plumbing Inspection & Repair');
    expect(booking.address, '123 Main St, San Francisco');
    expect(booking.status, BookingStatus.pending);
    expect(booking.pro.name, 'Marcus Johnson');
    expect(booking.total, r'$75');
  });

  test('Booking.service is the issueType title, not the description body', () {
    final booking = Booking.fromJson({
      'id': 'b1',
      'issueType': 'Bathroom tap dripping',
      'description': 'Hi! I am available to help with this task',
    });
    expect(booking.service, 'Bathroom tap dripping');
    expect(booking.description, 'Hi! I am available to help with this task');
  });

  test('Pro.fromJson rounds avgRating to one decimal', () {
    final pro = Pro.fromJson({'id': 'w1', 'avgRating': 3.6666666666666665, 'reviewCount': 3});
    expect(pro.rating, '3.7');
  });

  test('Booking.fromJson handles short ID safely without crash', () {
    final json = {'id': '123'};
    final booking = Booking.fromJson(json);
    expect(booking.ref, 'BK-#123000');
  });

  test('fetchBookings returns parsed bookings from backend response', () async {
    final fakeBooking = {
      'id': 'abc123def456',
      'clientId': 'client-1',
      'workerId': 'worker-1',
      'scheduledAt': '2026-08-01T10:00:00.000Z',
      'address': '123 Main St',
      'description': 'Plumbing Repair',
      'status': 'PENDING',
      'finalAmount': null,
      'createdAt': '2026-07-31T12:00:00.000Z',
      'updatedAt': '2026-07-31T12:00:00.000Z',
    };
    final service = BookingService(api: FakeApiClient({'bookings': [fakeBooking]}));
    final bookings = await service.fetchBookings();
    expect(bookings.length, greaterThanOrEqualTo(1));
    expect(bookings.first.id, 'abc123def456');
  });

  test('createBooking calls POST /bookings and returns Booking', () async {
    final fakeResponse = {
      'id': 'abc123def456',
      'clientId': 'client-1',
      'workerId': 'worker-1',
      'scheduledAt': '2026-08-01T10:00:00.000Z',
      'address': '123 Main St',
      'description': 'Plumbing Repair',
      'status': 'PENDING',
      'finalAmount': null,
      'createdAt': '2026-07-31T12:00:00.000Z',
      'updatedAt': '2026-07-31T12:00:00.000Z',
    };
    final service = BookingService(api: FakeApiClient(fakeResponse));
    final booking = await service.createBooking(
      workerId: 'worker-1',
      scheduledAt: '2026-08-01T10:00:00.000Z',
      address: '123 Main St',
      description: 'Plumbing Repair',
    );
    expect(booking.id, 'abc123def456');
    expect(booking.status, BookingStatus.pending);
  });
}

