import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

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
    expect(booking.total, '\$75.00');
  });
}
