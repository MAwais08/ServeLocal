import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/chat_service.dart';

class FakeApiClient extends ApiClient {
  dynamic mockResponse;
  FakeApiClient(this.mockResponse);

  @override
  Future<dynamic> get(String path) async => mockResponse;

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async => mockResponse;
}

void main() {
  group('startConversation', () {
    test('posts to /conversations/start and returns the conversation id', () async {
      final service = ChatService(api: FakeApiClient({'id': 'conv-1', 'participantOneId': 'a', 'participantTwoId': 'b'}));
      final id = await service.startConversation('worker-1');
      expect(id, 'conv-1');
    });
  });

  group('getMessages', () {
    test('maps a text message sent by the current user to fromClient matching the viewer role', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {'id': 'm1', 'senderId': 'me', 'content': 'Hello', 'createdAt': '2026-08-11T10:00:00.000Z'},
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.length, 1);
      expect(items.first.text, 'Hello');
      // Viewer is a client (isPro: false) and sent this themselves -> fromClient must be true.
      expect(items.first.fromClient, isTrue);
    });

    test('maps a text message sent by the other participant to fromClient matching their role', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {'id': 'm1', 'senderId': 'other-user', 'content': 'Hi there', 'createdAt': '2026-08-11T10:00:00.000Z'},
        ],
      }));
      // Viewer is a client (isPro: false); the OTHER participant must then be the worker -> fromClient false.
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.fromClient, isFalse);
    });

    test('maps a quote message into a ChatItem with quote fields populated', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'me',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'quote': {
              'id': 'q1',
              'price': '95.00',
              'message': 'Kitchen sink leak repair',
              'proposedAt': null,
              'status': 'PENDING',
            },
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.kind.toString(), contains('quote'));
      expect(items.first.price, r'$95');
      expect(items.first.title, 'Kitchen sink leak repair');
      expect(items.first.refId, 'q1');
      expect(items.first.quoteStatus, 'PENDING');
      expect(items.first.accepted, isFalse);
    });

    test('maps an image message using imageUrl, not imageBytes', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {'id': 'm1', 'senderId': 'me', 'imageUrl': 'https://example.com/photo.jpg', 'createdAt': '2026-08-11T10:00:00.000Z'},
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.imageUrl, 'https://example.com/photo.jpg');
    });

    test('returns an empty list when the response has no messages array', () async {
      final service = ChatService(api: FakeApiClient({'unexpected': true}));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items, isEmpty);
    });
  });
}
