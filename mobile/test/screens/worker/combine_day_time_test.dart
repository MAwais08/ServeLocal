import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/screens/worker/incoming_request_screen.dart';

void main() {
  final day = DateTime(2026, 11, 13);

  test('every time pill in the Suggest-another-time sheet maps to its own hour', () {
    expect(combineDayAndTime(day, '9:00 AM'), DateTime(2026, 11, 13, 9));
    expect(combineDayAndTime(day, '11:00 AM'), DateTime(2026, 11, 13, 11));
    expect(combineDayAndTime(day, '1:00 PM'), DateTime(2026, 11, 13, 13));
    expect(combineDayAndTime(day, '3:00 PM'), DateTime(2026, 11, 13, 15));
    expect(combineDayAndTime(day, '5:00 PM'), DateTime(2026, 11, 13, 17));
  });

  test('noon and midnight labels read correctly', () {
    expect(combineDayAndTime(day, '12:00 PM'), DateTime(2026, 11, 13, 12));
    expect(combineDayAndTime(day, '12:30 AM'), DateTime(2026, 11, 13, 0, 30));
  });

  test('an unreadable label falls back to 9:00 AM instead of throwing', () {
    expect(combineDayAndTime(day, 'whenever'), DateTime(2026, 11, 13, 9));
  });
}
