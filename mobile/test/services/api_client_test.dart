import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:servlocal/services/api_client.dart';

void main() {
  group('ApiClient Helpers', () {
    test('formatE164 formats 10-digit phone numbers correctly', () {
      expect(ApiClient.formatE164('3001234567'), equals('+13001234567'));
      expect(ApiClient.formatE164('03001234567'), equals('+103001234567'));
      expect(ApiClient.formatE164('+923001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('+15551234567'), equals('+15551234567'));
    });
  });

  group('session rejection', () {
    Future<int> callsFor(int status, String error) async {
      var calls = 0;
      ApiClient.onSessionRejected = () => calls++;
      await http.runWithClient(
        () async {
          try {
            await ApiClient(baseUrl: 'http://x/api', token: 't').get('/users/me');
          } on ApiException {
            // expected: the request still fails for the caller
          }
        },
        () => MockClient((_) async => http.Response(jsonEncode({'error': error}), status)),
      );
      return calls;
    }

    tearDown(() => ApiClient.onSessionRejected = null);

    test('a suspended or expired session notifies the app', () async {
      expect(await callsFor(401, 'This account is suspended or no longer exists'), 1);
      expect(await callsFor(401, 'Invalid or expired token'), 1);
    });

    test('ordinary failures do not end the session', () async {
      expect(await callsFor(401, 'Invalid email or password'), 0);
      expect(await callsFor(401, 'Current password is incorrect'), 0);
      expect(await callsFor(403, 'This account is suspended or no longer exists'), 0);
      expect(await callsFor(500, 'Internal server error'), 0);
    });
  });
}
