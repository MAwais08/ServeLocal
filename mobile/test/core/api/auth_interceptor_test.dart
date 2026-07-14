import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/api/auth_interceptor.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_state.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

final _refProvider = Provider<Ref>((ref) => ref);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.statusCode);
  final int statusCode;
  RequestOptions? capturedOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    capturedOptions = options;
    return ResponseBody.fromString(
      '{}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('attaches Authorization header when a token is present', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'seeded-token')),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(200);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await dio.get<void>('/ping');

    expect(adapter.capturedOptions?.headers['Authorization'], 'Bearer seeded-token');
  });

  test('omits Authorization header when no token is present', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(200);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await dio.get<void>('/ping');

    expect(adapter.capturedOptions?.headers.containsKey('Authorization'), isFalse);
  });

  test('signs out when a request comes back 401', () async {
    final mockTokenStorage = MockTokenStorage();
    when(() => mockTokenStorage.clearToken()).thenAnswer((_) async {});
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(mockTokenStorage),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'expired-token')),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(401);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await expectLater(dio.get<void>('/protected'), throwsA(isA<DioException>()));
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authNotifierProvider).isLoggedIn, isFalse);
    verify(() => mockTokenStorage.clearToken()).called(1);
  });
}
