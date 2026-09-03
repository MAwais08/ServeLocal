import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

/// A5–A7 honesty guarantee: `ServiceGig.fromJson` must pass through whatever the
/// API reports for the worker's rating / review count, and — when the API sends
/// neither (the gig-list endpoint currently sends neither) — must fall back to a
/// visible zero, never a fabricated "5.0". A made-up star rating on a gig card
/// is a lie told to a client choosing who enters their home.
void main() {
  group('ServiceGig.fromJson worker rating / review count', () {
    test('preserves the values the API actually sent', () {
      final gig = ServiceGig.fromJson({
        'workerRating': 4.6,
        'reviewCount': 12,
        'title': 't',
        'price': 20,
        'worker': {'fullName': 'Sam Rivera'},
        'category': {'name': 'Plumbing'},
      });

      expect(gig.workerRating, 4.6);
      expect(gig.reviewCount, 12);
    });

    test('defaults to an honest zero when the payload carries neither', () {
      final gig = ServiceGig.fromJson({
        'title': 't',
        'price': 20,
        'worker': {'fullName': 'Sam Rivera'},
        'category': {'name': 'Plumbing'},
      });

      expect(gig.workerRating, 0.0);
      expect(gig.reviewCount, 0);
    });
  });
}
