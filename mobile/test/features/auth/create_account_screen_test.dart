import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/create_account_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockTokenStorage mockTokenStorage;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockTokenStorage = MockTokenStorage();
  });

  Widget wrap(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/create-account',
          routes: [
            GoRoute(path: '/create-account', builder: (context, state) => const CreateAccountScreen()),
            GoRoute(
              path: '/verify-phone',
              builder: (context, state) => Text('verify phone stub: ${state.extra}'),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('shows validation errors and does not call the repository on empty submit', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.ensureVisible(find.byKey(const Key('create_account_submit_button')));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pump();

    expect(find.text('Full name is required'), findsOneWidget);
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter a valid phone number, e.g. +15555550123'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    verifyNever(() => mockAuthRepository.signUp(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
          password: any(named: 'password'),
        ));
  });

  testWidgets('successful signup stores the token and navigates to /verify-phone with the phone', (tester) async {
    when(() => mockAuthRepository.signUp(
          fullName: 'Jenna Torres',
          email: 'jenna@example.com',
          phone: '+15555550123',
          password: 'hunter2hunter',
        )).thenAnswer(
      (_) async => const AuthResult(token: 'abc123', userId: 'user-1', email: 'jenna@example.com', fullName: 'Jenna Torres'),
    );
    when(() => mockTokenStorage.writeToken('abc123')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '+15555550123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.ensureVisible(find.byKey(const Key('create_account_submit_button')));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pumpAndSettle();

    expect(container.read(authNotifierProvider).isLoggedIn, isTrue);
    expect(find.text('verify phone stub: +15555550123'), findsOneWidget);
  });

  testWidgets('typing just the local 10-digit number (matching the +1 prefix) sends full E.164 to signUp', (tester) async {
    when(() => mockAuthRepository.signUp(
          fullName: 'Jenna Torres',
          email: 'jenna@example.com',
          phone: '+15555550123',
          password: 'hunter2hunter',
        )).thenAnswer(
      (_) async => const AuthResult(token: 'abc123', userId: 'user-1', email: 'jenna@example.com', fullName: 'Jenna Torres'),
    );
    when(() => mockTokenStorage.writeToken('abc123')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    // No "+1" typed here — the field's own "🇺🇸 +1" prefix implies this is
    // all the user needs to enter.
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '5555550123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.ensureVisible(find.byKey(const Key('create_account_submit_button')));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pumpAndSettle();

    expect(container.read(authNotifierProvider).isLoggedIn, isTrue);
    expect(find.text('verify phone stub: +15555550123'), findsOneWidget);
  });

  testWidgets('rejects a phone number that is too short and does not call the repository', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '555123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.ensureVisible(find.byKey(const Key('create_account_submit_button')));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pump();

    expect(find.text('Enter a valid phone number, e.g. +15555550123'), findsOneWidget);
    verifyNever(() => mockAuthRepository.signUp(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
          password: any(named: 'password'),
        ));
  });

  testWidgets('shows an error message on duplicate email/phone (409)', (tester) async {
    when(() => mockAuthRepository.signUp(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          phone: any(named: 'phone'),
          password: any(named: 'password'),
        )).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/auth/signup'),
        response: Response(requestOptions: RequestOptions(path: '/auth/signup'), statusCode: 409),
      ),
    );

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('create_account_full_name_field')), 'Jenna Torres');
    await tester.enterText(find.byKey(const Key('create_account_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('create_account_phone_field')), '+15555550123');
    await tester.enterText(find.byKey(const Key('create_account_password_field')), 'hunter2hunter');
    await tester.ensureVisible(find.byKey(const Key('create_account_submit_button')));
    await tester.tap(find.byKey(const Key('create_account_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('An account with this email or phone already exists'), findsOneWidget);
  });
}
