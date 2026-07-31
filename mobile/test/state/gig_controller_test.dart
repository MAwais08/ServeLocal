import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('GigController initializes with empty lists', () {
    final controller = GigController();
    expect(controller.myGigs, isEmpty);
    expect(controller.browseGigs, isEmpty);
    expect(controller.isLoading, isFalse);
  });
}
