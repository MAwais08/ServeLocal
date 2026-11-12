import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/utils/area_label.dart';

void main() {
  test('with commas, only the last city/state segments are kept', () {
    expect(publicAreaLabel('12 Maple St, Austin, TX 78701'), 'Austin, TX 78701');
    expect(publicAreaLabel('Apt 4B, 99 Pine Rd, Dallas, TX'), 'Dallas, TX');
    expect(publicAreaLabel('12 Maple St, Austin'), 'Austin');
  });

  test('without commas, only state + ZIP is kept, never the street', () {
    expect(publicAreaLabel('12 Maple St Austin TX 78701'), 'TX 78701');
    expect(publicAreaLabel('12 Maple St 78701'), 'Near 78701');
    expect(publicAreaLabel('12 Maple St'), 'Local area');
  });

  test('empty or comma-only input falls back safely', () {
    expect(publicAreaLabel(''), 'Local area');
    expect(publicAreaLabel('12 Maple St,'), 'Local area');
  });

  test('the result never contains a street number', () {
    for (final a in ['12 Maple St, Austin, TX 78701', '12 Maple St Austin TX 78701', '500 Main Street 90210']) {
      expect(publicAreaLabel(a).contains(RegExp(r'\b(12|500)\b')), isFalse, reason: a);
    }
  });
}
