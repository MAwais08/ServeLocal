import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

void main() {
  group('Pro.fromJson', () {
    test('parses rating from avgRating and reviews from reviewCount', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
        'avgRating': 4.5,
        'reviewCount': 12,
        'visitFee': 80,
        'bio': 'Licensed plumber',
      });

      expect(pro.rating, '4.5');
      expect(pro.reviews, '12 reviews');
    });

    test('reports an honest 0.0 rating when avgRating is null (no reviews yet)', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
        'avgRating': null,
        'reviewCount': 0,
      });

      // The fabricated '5.0' fallback was removed: a worker with zero reviews
      // now reports 0.0, and screens must render a neutral "New" state rather
      // than a made-up star count.
      expect(pro.rating, '0.0');
      expect(pro.reviews, '0 reviews');
    });
  });
}
