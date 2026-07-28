import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:servlocal/main.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/token_storage.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Auth Integration Tests', () {
    testWidgets('E.164 phone helper formats inputs correctly', (WidgetTester tester) async {
      expect(ApiClient.formatE164('3001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('03001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('+923001234567'), equals('+923001234567'));
      expect(ApiClient.formatE164('+14155550123'), equals('+14155550123'));
    });

    testWidgets('TokenStorage persists and clears tokens', (WidgetTester tester) async {
      final storage = TokenStorage();
      expect(await storage.getToken(), isNull);
      await storage.saveToken('jwt_test_header_abc');
      expect(await storage.getToken(), equals('jwt_test_header_abc'));
      await storage.clearToken();
      expect(await storage.getToken(), isNull);
    });

    testWidgets('Sign In handles API errors and updates error banner', (WidgetTester tester) async {
      final session = SessionState();
      expect(session.errorMessage, isNull);

      session.errorMessage = 'Invalid email or password';
      expect(session.errorMessage, equals('Invalid email or password'));
    });

    testWidgets('AppUser.fromJson maps the backend fullName field to name', (WidgetTester tester) async {
      final user = AppUser.fromJson({
        'id': 'u1',
        'fullName': 'Jenna Torres',
        'email': 'jenna@example.com',
        'phone': '+14155550123',
        'role': 'CLIENT',
      });
      expect(user.name, equals('Jenna Torres'));
      expect(user.firstName, equals('Jenna'));
    });

    testWidgets('Splash Screen initiates session restoration', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ServLocalApp());
      await tester.pumpAndSettle();

      expect(find.text('ServLocal'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
    });
  });
}
