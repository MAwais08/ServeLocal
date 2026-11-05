import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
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

    test('maps a quote proposedAt into BOTH a display label and a raw DateTime', () async {
      // Built local-then-UTC so the expectation holds in any timezone.
      final proposed = DateTime(2026, 8, 15, 14, 30);
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'quote': {
              'id': 'q1',
              'price': '95.00',
              'message': 'Kitchen sink leak repair',
              'proposedAt': proposed.toUtc().toIso8601String(),
              'status': 'PENDING',
            },
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.date, '8/15/2026 at 2:30 PM');
      // The raw DateTime is what BookingDraft.selectedDateTime needs — without
      // it the booking gets scheduled by keyword-parsing the label instead.
      expect(items.first.proposedAt, proposed);
    });

    test('leaves proposedAt null and the label empty when the quote proposed no date', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'quote': {'id': 'q1', 'price': '95.00', 'proposedAt': null, 'status': 'PENDING'},
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.proposedAt, isNull);
      expect(items.first.date, '');
    });

    test('renders a job-offer message as a placeholder rather than an empty bubble', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'content': null,
            'jobOfferId': 'jo-1',
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.text, 'Sent an offer');
    });

    test('maps a job offer that carries its details into an offer card', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'content': null,
            'jobOfferId': 'jo-1',
            'jobOffer': {'id': 'jo-1', 'price': '85.00', 'estimatedMinutes': 45, 'message': 'Can come today', 'status': 'ACCEPTED'},
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.kind, ChatItemKind.offer);
      expect(items.first.price, r'$85');
      expect(items.first.text, '45 min');
      expect(items.first.title, 'Can come today');
      expect(items.first.accepted, isTrue);
    });

    test('maps the posted job behind a quote so a booking can use its title and description', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'quote': {
              'id': 'q1',
              'price': '85.00',
              'message': 'Can come today',
              'status': 'ACCEPTED',
              'jobPost': {'title': 'Kitchen tap', 'description': 'Drips all night'},
            },
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.jobTitle, 'Kitchen tap');
      expect(items.first.jobDescription, 'Drips all night');
    });

    test('renders an appointment-request message as a placeholder rather than an empty bubble', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'content': null,
            'appointmentRequestId': 'ar-1',
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.text, 'Proposed an appointment');
    });

    test('a job-offer message that also carries content keeps its real content', () async {
      final service = ChatService(api: FakeApiClient({
        'messages': [
          {
            'id': 'm1',
            'senderId': 'other-user',
            'createdAt': '2026-08-11T10:00:00.000Z',
            'content': 'I can do this Friday',
            'jobOfferId': 'jo-1',
          },
        ],
      }));
      final items = await service.getMessages('conv-1', currentUserId: 'me', isPro: false);
      expect(items.first.text, 'I can do this Friday');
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
