import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/auth/sign_in_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockTokenStorage extends Mock implements TokenStorage {}

Widget _wrap(List<Override> overrides) {
  final router = GoRouter(
    initialLocation: '/sign-in',
    routes: [
      GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen()),
      GoRoute(path: '/create-account', builder: (context, state) => const Text('create account stub')),
      GoRoute(path: '/forgot-password', builder: (context, state) => const Text('forgot password stub')),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockTokenStorage mockTokenStorage;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockTokenStorage = MockTokenStorage();
  });

  testWidgets('shows validation errors and does not call the repository on empty submit', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    verifyNever(() => mockAuthRepository.signIn(email: any(named: 'email'), password: any(named: 'password')));
  });

  testWidgets('successful sign-in stores the token and flips auth state to logged in', (tester) async {
    when(() => mockAuthRepository.signIn(email: 'jenna@example.com', password: 'hunter2')).thenAnswer(
      (_) async => const AuthResult(token: 'abc123', userId: 'user-1', email: 'jenna@example.com', fullName: 'Jenna Torres'),
    );
    when(() => mockTokenStorage.writeToken('abc123')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/sign-in',
          routes: [GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen())],
        ),
      ),
    ));

    await tester.enterText(find.byKey(const Key('sign_in_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('sign_in_password_field')), 'hunter2');
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();

    expect(container.read(authNotifierProvider).isLoggedIn, isTrue);
    expect(container.read(authNotifierProvider).token, 'abc123');
  });

  testWidgets('shows an error message on invalid credentials (401)', (tester) async {
    when(() => mockAuthRepository.signIn(email: 'jenna@example.com', password: 'wrongpass')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        response: Response(requestOptions: RequestOptions(path: '/auth/login'), statusCode: 401),
      ),
    );

    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.enterText(find.byKey(const Key('sign_in_email_field')), 'jenna@example.com');
    await tester.enterText(find.byKey(const Key('sign_in_password_field')), 'wrongpass');
    await tester.tap(find.byKey(const Key('sign_in_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password'), findsOneWidget);
  });

  testWidgets('tapping "Create account" navigates to /create-account', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('create account stub'), findsOneWidget);
  });

  testWidgets('tapping "Forgot password?" navigates to /forgot-password', (tester) async {
    await tester.pumpWidget(_wrap([
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
      tokenStorageProvider.overrideWithValue(mockTokenStorage),
    ]));

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.text('forgot password stub'), findsOneWidget);
  });
}
