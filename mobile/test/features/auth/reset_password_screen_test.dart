import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/reset_password_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/reset-password',
        routes: [
          GoRoute(path: '/reset-password', builder: (context, state) => const ResetPasswordScreen()),
          GoRoute(path: '/sign-in', builder: (context, state) => const Text('sign in stub')),
        ],
        redirect: (context, state) => null,
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('shows a validation error when passwords do not match', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '123456');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'different123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
    verifyNever(() => mockAuthRepository.confirmPasswordReset(
          email: any(named: 'email'),
          code: any(named: 'code'),
          newPassword: any(named: 'newPassword'),
        ));
  });

  testWidgets('successful reset navigates to /sign-in', (tester) async {
    when(() => mockAuthRepository.confirmPasswordReset(
          email: '',
          code: '123456',
          newPassword: 'newpassword123',
        )).thenAnswer((_) async => true);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '123456');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'newpassword123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('sign in stub'), findsOneWidget);
  });

  testWidgets('shows an error message on an invalid/expired code', (tester) async {
    when(() => mockAuthRepository.confirmPasswordReset(
          email: '',
          code: '000000',
          newPassword: 'newpassword123',
        )).thenAnswer((_) async => false);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('reset_password_code_field')), '000000');
    await tester.enterText(find.byKey(const Key('reset_password_new_password_field')), 'newpassword123');
    await tester.enterText(find.byKey(const Key('reset_password_confirm_password_field')), 'newpassword123');
    await tester.tap(find.byKey(const Key('reset_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Invalid or expired code'), findsOneWidget);
  });
}
