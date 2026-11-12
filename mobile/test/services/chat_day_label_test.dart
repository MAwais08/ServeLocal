import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/chat_service.dart';

class _Api extends ApiClient {
  _Api(this.res);
  final dynamic res;
  @override
  Future<dynamic> get(String path) async => res;
}

void main() {
  final now = DateTime(2026, 11, 11, 9);

  test('labels today, yesterday, this year and other years', () {
    expect(chatDayLabel(DateTime(2026, 11, 11, 1), now: now), 'Today');
    expect(chatDayLabel(DateTime(2026, 11, 10, 23), now: now), 'Yesterday');
    expect(chatDayLabel(DateTime(2026, 11, 9, 12), now: now), 'Mon 9 Nov');
    expect(chatDayLabel(DateTime(2025, 12, 31, 12), now: now), 'Wed 31 Dec 2025');
  });

  test('sameChatDay compares calendar days, not 24-hour spans', () {
    expect(sameChatDay(DateTime(2026, 11, 10, 23, 59), DateTime(2026, 11, 11, 0, 1)), isFalse);
    expect(sameChatDay(DateTime(2026, 11, 11, 0, 1), DateTime(2026, 11, 11, 23, 59)), isTrue);
  });

  test('every message from the server carries its send time', () async {
    final service = ChatService(api: _Api({
      'messages': [
        {'id': 'm1', 'senderId': 'me', 'content': 'Hi', 'createdAt': '2026-11-09T10:00:00.000Z'},
        {'id': 'm2', 'senderId': 'x', 'imageUrl': 'https://x/y.jpg', 'createdAt': '2026-11-10T10:00:00.000Z'},
      ],
    }));
    final items = await service.getMessages('c1', currentUserId: 'me', isPro: false);
    expect(items.map((i) => i.sentAt != null), [true, true]);
    expect(items.first.sentAt!.isBefore(items.last.sentAt!), isTrue);
  });
}
