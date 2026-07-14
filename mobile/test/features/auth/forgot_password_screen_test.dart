import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/forgot_password_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/forgot-password',
        routes: [
          GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
          GoRoute(
            path: '/reset-password',
            builder: (context, state) => Text('reset password stub: ${state.extra}'),
          ),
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

  testWidgets('shows a validation error on an invalid email', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'not-an-email');
    await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    verifyNever(() => mockAuthRepository.requestPasswordReset(any()));
  });

  testWidgets('successful request navigates to /reset-password with the email', (tester) async {
    when(() => mockAuthRepository.requestPasswordReset('jenna@example.com')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('forgot_password_email_field')), 'jenna@example.com');
    await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('reset password stub: jenna@example.com'), findsOneWidget);
  });
}
