import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

/// A5–A7 honesty guarantee: `Pro.fromJson` must report `0.0` / `0 reviews` for a
/// worker the API gave no `avgRating` for — the old fabricated `5.0` was removed
/// precisely because a plausible star count is a lie told to a client choosing
/// who enters their home. When real aggregates ARE present they must pass
/// through verbatim.
void main() {
  group('Pro.fromJson rating / review count', () {
    test('a worker with no avgRating reports 0.0 and "0 reviews", never 5.0', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
      });

      expect(pro.rating, '0.0');
      expect(pro.rating, isNot('5.0'));
      expect(pro.reviews, '0 reviews');
    });

    test('real aggregates from the API pass through unchanged', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
        'avgRating': 4.5,
        'reviewCount': 9,
      });

      expect(pro.rating, '4.5');
      expect(pro.reviews, '9 reviews');
    });
  });
}
