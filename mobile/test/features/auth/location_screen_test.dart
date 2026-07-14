import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/location_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/location',
        routes: [
          GoRoute(path: '/location', builder: (context, state) => const LocationScreen()),
          GoRoute(path: '/home', builder: (context, state) => const Text('home stub')),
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

  testWidgets('shows a validation error and does not call the repository on empty submit', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('location_submit_button')));
    await tester.pump();

    expect(find.text('Enter your location'), findsOneWidget);
    verifyNever(() => mockAuthRepository.updateLocation(any()));
  });

  testWidgets('successful submit navigates to /home', (tester) async {
    when(() => mockAuthRepository.updateLocation('San Francisco, CA')).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.enterText(find.byKey(const Key('location_field')), 'San Francisco, CA');
    await tester.tap(find.byKey(const Key('location_submit_button')));
    await tester.pumpAndSettle();

    verify(() => mockAuthRepository.updateLocation('San Francisco, CA')).called(1);
    expect(find.text('home stub'), findsOneWidget);
  });

  testWidgets('tapping Skip for now navigates to /home without calling the repository', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.tap(find.byKey(const Key('location_skip_button')));
    await tester.pumpAndSettle();

    expect(find.text('home stub'), findsOneWidget);
    verifyNever(() => mockAuthRepository.updateLocation(any()));
  });
}
