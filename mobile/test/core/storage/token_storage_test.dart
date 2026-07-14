import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockFlutterSecureStorage mockStorage;
  late TokenStorage tokenStorage;

  setUp(() {
    mockStorage = MockFlutterSecureStorage();
    tokenStorage = TokenStorage(mockStorage);
  });

  test('writeToken writes to secure storage under the auth_token key', () async {
    when(() => mockStorage.write(key: any(named: 'key'), value: any(named: 'value')))
        .thenAnswer((_) async {});

    await tokenStorage.writeToken('abc123');

    verify(() => mockStorage.write(key: 'auth_token', value: 'abc123')).called(1);
  });

  test('readToken returns the stored value', () async {
    when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer((_) async => 'abc123');

    final result = await tokenStorage.readToken();

    expect(result, 'abc123');
  });

  test('readToken returns null when nothing is stored', () async {
    when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer((_) async => null);

    final result = await tokenStorage.readToken();

    expect(result, isNull);
  });

  test('clearToken deletes the stored value', () async {
    when(() => mockStorage.delete(key: any(named: 'key'))).thenAnswer((_) async {});

    await tokenStorage.clearToken();

    verify(() => mockStorage.delete(key: 'auth_token')).called(1);
  });
}
