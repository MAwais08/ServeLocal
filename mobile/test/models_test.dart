import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/theme.dart';

void main() {
  group('Booking.fromJson', () {
    test('parses scheduledAt into a real DateTime', () {
      const utcIso = '2026-08-10T14:00:00.000Z';
      final expectedLocal = DateTime.parse(utcIso).toLocal();

      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'scheduledAt': utcIso,
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
        'finalAmount': '95',
      });

      expect(booking.scheduledAt, isNotNull);
      expect(booking.scheduledAt, expectedLocal);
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

    test('parses the client id from the nested client object', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
        'client': {'id': 'client-42', 'fullName': 'Jenna Torres'},
      });

      expect(booking.clientId, 'client-42');
      expect(booking.clientName, 'Jenna Torres');
    });

    test('clientId defaults to empty string when the payload has no client object', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
      });

      expect(booking.clientId, '');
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

  group('JobPost.fromJson', () {
    test('parses string-serialized budgetMin and budgetMax safely', () {
      final job = JobPost.fromJson({
        'id': 'job-123',
        'title': 'Leaky pipe',
        'budgetMode': 'SET_RANGE',
        'budgetMin': '150',
        'budgetMax': '250',
      });

      expect(job.budgetMin, equals(150.0));
      expect(job.budgetMax, equals(250.0));
      expect(job.budget, equals(r'$150 - $250'));
    });

    test('parses numeric budgetMin and budgetMax', () {
      final job = JobPost.fromJson({
        'id': 'job-456',
        'title': 'Leaky pipe',
        'budgetMode': 'SET_RANGE',
        'budgetMin': 100,
        'budgetMax': 200,
      });

      expect(job.budgetMin, equals(100.0));
      expect(job.budgetMax, equals(200.0));
      expect(job.budget, equals(r'$100 - $200'));
    });
  });

  group('ChatItem quote status', () {
    test('closed is true for DECLINED and SUPERSEDED, false otherwise', () {
      ChatItem quoteWith(String status) => ChatItem(
            kind: ChatItemKind.quote,
            fromClient: true,
            time: 'Just now',
            price: r'$95',
            refId: 'q1',
            quoteStatus: status,
          );

      expect(quoteWith('PENDING').closed, isFalse);
      expect(quoteWith('ACCEPTED').closed, isFalse);
      expect(quoteWith('DECLINED').closed, isTrue);
      expect(quoteWith('SUPERSEDED').closed, isTrue);
    });
  });
}
