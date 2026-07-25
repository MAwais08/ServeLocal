import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';

void main() {
  group('ApiClient Helpers', () {
    test('formatE164 formats 10-digit US phone numbers correctly', () {
      expect(ApiClient.formatE164('5551234567'), equals('+15551234567'));
      expect(ApiClient.formatE164('(555) 123-4567'), equals('+15551234567'));
      expect(ApiClient.formatE164('+15551234567'), equals('+15551234567'));
    });
  });
}
