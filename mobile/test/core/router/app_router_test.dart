import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/splash/splash_screen.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

void main() {
  testWidgets('redirects to Sign In when there is no stored token', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Welcome back'), findsOneWidget);
  });

  testWidgets('redirects to the home placeholder when a token is stored', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'stored-token')),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('What do you need fixed today?'), findsOneWidget);
  });

  testWidgets('a logged-in session is not bounced away from /verify-phone', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'stored-token')),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/verify-phone', extra: '+15555550123');
    await tester.pumpAndSettle();

    expect(find.text('Verify your number'), findsOneWidget);
  });

  testWidgets('a logged-out session hitting /verify-phone directly is bounced to Sign In', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
        healthCheckProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/verify-phone', extra: '+15555550123');
    await tester.pumpAndSettle();

    expect(find.textContaining('Welcome back'), findsOneWidget);
  });
}
