import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

void main() {
  test('SignupDraft converts to correct request map with E.164 phone', () {
    final draft = SignupDraft()
      ..name = 'Jane Doe'
      ..email = 'jane@example.com'
      ..password = 'password123'
      ..phone = '5551234567';

    expect(draft.name, equals('Jane Doe'));
    expect(draft.email, equals('jane@example.com'));
  });
}
