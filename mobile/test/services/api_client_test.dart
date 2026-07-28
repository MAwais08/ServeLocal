import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';

void main() {
  group('ApiClient Helpers', () {
    test('formatE164 formats 10-digit phone numbers correctly', () {
      expect(ApiClient.formatE164('3001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('03001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('+923001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('+15551234567'), equals('+15551234567'));
    });
  });
}
