import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/features/auth/auth_repository.dart';
import 'package:mobile/features/auth/verify_phone_screen.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

Widget wrap(ProviderContainer container, {String phone = '+15555550123'}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(
        initialLocation: '/verify-phone',
        initialExtra: phone,
        routes: [
          GoRoute(
            path: '/verify-phone',
            builder: (context, state) => const VerifyPhoneScreen(),
          ),
          GoRoute(path: '/location', builder: (context, state) => const Text('location stub')),
        ],
      ),
    ),
  );
}

void main() {
  late MockAuthRepository mockAuthRepository;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
  });

  testWidgets('tapping Verify with a correct code navigates to /location', (tester) async {
    when(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: '123456'))
        .thenAnswer((_) async => true);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('verify_phone_code_field')), '123456');
    await tester.tap(find.byKey(const Key('verify_phone_verify_button')));
    await tester.pumpAndSettle();

    expect(find.text('location stub'), findsOneWidget);
  });

  testWidgets('tapping Verify with a wrong code shows an error and stays on the screen', (tester) async {
    when(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: '000000'))
        .thenAnswer((_) async => false);

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('verify_phone_code_field')), '000000');
    await tester.tap(find.byKey(const Key('verify_phone_verify_button')));
    await tester.pumpAndSettle();

    expect(find.text('Invalid or expired code'), findsOneWidget);
    expect(find.text('location stub'), findsNothing);
  });

  testWidgets('tapping Resend calls sendOtp again', (tester) async {
    when(() => mockAuthRepository.sendOtp(any())).thenAnswer((_) async {});

    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pump();
    await tester.tap(find.byKey(const Key('verify_phone_resend_button')));
    await tester.pump();

    verify(() => mockAuthRepository.sendOtp('+15555550123')).called(1);
  });

  testWidgets('tapping Skip for now navigates to /location without calling verifyOtp', (tester) async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(mockAuthRepository),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pump();
    await tester.tap(find.byKey(const Key('verify_phone_skip_button')));
    await tester.pumpAndSettle();

    expect(find.text('location stub'), findsOneWidget);
    verifyNever(() => mockAuthRepository.verifyOtp(phone: any(named: 'phone'), code: any(named: 'code')));
  });
}
