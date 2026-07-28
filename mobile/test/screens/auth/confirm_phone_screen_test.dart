import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/routes.dart';
import 'package:servlocal/screens/auth/confirm_phone_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('rejects an invalid phone number', (tester) async {
    final signup = SignupController();
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(value: signup, child: const ConfirmPhoneScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '123');
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Enter a valid phone number'), findsOneWidget);
    expect(signup.isCompletingSocialProfile, isFalse);
  });

  testWidgets('submitting a valid phone stores it and marks completingSocialProfile', (tester) async {
    final signup = SignupController();
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          Routes.verifyPhone: (_) => const Scaffold(body: Text('Verify Phone Placeholder')),
        },
        home: ChangeNotifierProvider.value(value: signup, child: const ConfirmPhoneScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '5551234567');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(signup.draft.phone, equals('5551234567'));
    expect(signup.isCompletingSocialProfile, isTrue);
    expect(find.text('Verify Phone Placeholder'), findsOneWidget);
  });
}
