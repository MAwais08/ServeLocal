import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SessionState starts unsigned in with no error', () {
    final session = SessionState();
    expect(session.isSignedIn, isFalse);
    expect(session.user, isNull);
    expect(session.errorMessage, isNull);
  });
}
