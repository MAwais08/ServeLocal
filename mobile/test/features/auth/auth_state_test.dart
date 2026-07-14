import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_state.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late MockTokenStorage mockTokenStorage;
  late ProviderContainer container;

  setUp(() {
    mockTokenStorage = MockTokenStorage();
    container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(mockTokenStorage)],
    );
  });

  tearDown(() => container.dispose());

  test('initial state is checking, with no token', () {
    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isTrue);
    expect(state.token, isNull);
    expect(state.isLoggedIn, isFalse);
  });

  test('checkStoredSession loads a stored token and stops checking', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => 'stored-token');

    await container.read(authNotifierProvider.notifier).checkStoredSession();

    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isFalse);
    expect(state.token, 'stored-token');
    expect(state.isLoggedIn, isTrue);
  });

  test('checkStoredSession with no stored token results in signed-out state', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => null);

    await container.read(authNotifierProvider.notifier).checkStoredSession();

    expect(container.read(authNotifierProvider).isLoggedIn, isFalse);
  });

  test('signOut clears the stored token and updates state', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => 'stored-token');
    when(() => mockTokenStorage.clearToken()).thenAnswer((_) async {});
    await container.read(authNotifierProvider.notifier).checkStoredSession();

    await container.read(authNotifierProvider.notifier).signOut();

    final state = container.read(authNotifierProvider);
    expect(state.isLoggedIn, isFalse);
    expect(state.token, isNull);
    verify(() => mockTokenStorage.clearToken()).called(1);
  });

  test('signIn stores the token and updates state to logged in', () async {
    when(() => mockTokenStorage.writeToken('new-token')).thenAnswer((_) async {});

    await container.read(authNotifierProvider.notifier).signIn('new-token');

    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isFalse);
    expect(state.token, 'new-token');
    expect(state.isLoggedIn, isTrue);
    verify(() => mockTokenStorage.writeToken('new-token')).called(1);
  });
}
