import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/theme.dart';

void main() {
  group('Booking.fromJson', () {
    test('parses scheduledAt into a real DateTime', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'scheduledAt': '2026-08-10T14:00:00.000Z',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
        'finalAmount': '95',
      });

      expect(booking.scheduledAt, isNotNull);
      expect(booking.scheduledAt!.year, 2026);
      expect(booking.scheduledAt!.month, 8);
      expect(booking.scheduledAt!.day, 10);
    });

    test('leaves scheduledAt null when the payload has no scheduledAt', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
      });

      expect(booking.scheduledAt, isNull);
    });
  });

  test('the plain Booking constructor defaults scheduledAt to null', () {
    final booking = Booking(
      ref: 'BK-#ABC123',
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
    );

    expect(booking.scheduledAt, isNull);
  });
}
