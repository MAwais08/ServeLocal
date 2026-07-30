import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('ChatController defaults activeThread to Marcus Johnson', () {
    final chat = ChatController();
    expect(chat.activeThread, equals('Marcus Johnson'));
  });

  test('ChatController can open a thread and activeThread returns it', () {
    final chat = ChatController();
    chat.open('Sarah Chen');
    expect(chat.activeThread, equals('Sarah Chen'));
  });

  test('ChatController open notifies listeners', () {
    final chat = ChatController();
    var listenerCalled = false;
    chat.addListener(() {
      listenerCalled = true;
    });

    chat.open('Sarah Chen');
    expect(listenerCalled, isTrue);
  });

  test('ChatController thread returns existing thread for Marcus Johnson', () {
    final chat = ChatController();
    final thread = chat.thread('Marcus Johnson');
    expect(thread, isNotEmpty);
    expect(thread.length, greaterThan(0));
  });

  test('ChatController thread for a never-opened partner starts empty, not an error', () {
    final chat = ChatController();
    final thread = chat.thread('Someone New');
    expect(thread, isEmpty);
  });
}
