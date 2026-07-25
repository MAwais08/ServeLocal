import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servlocal/services/token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TokenStorage saves, retrieves, and clears token', () async {
    final storage = TokenStorage();
    expect(await storage.getToken(), isNull);

    await storage.saveToken('test_jwt_123');
    expect(await storage.getToken(), equals('test_jwt_123'));

    await storage.clearToken();
    expect(await storage.getToken(), isNull);
  });
}
