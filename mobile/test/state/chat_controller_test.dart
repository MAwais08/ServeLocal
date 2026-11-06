import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/chat_service.dart';
import 'package:servlocal/services/quote_service.dart';
import 'package:servlocal/state/app_state.dart';

class FakeChatService extends ChatService {
  FakeChatService({this.conversationId = 'conv-1', this.messages = const []});
  final String conversationId;
  final List<ChatItem> messages;
  int getMessagesCallCount = 0;
  List<ChatItem> olderPage = const [];

  @override
  Future<String> startConversation(String otherUserId) async => conversationId;

  @override
  Future<List<ChatItem>> getMessages(String conversationId, {required String currentUserId, required bool isPro, int page = 1}) async {
    getMessagesCallCount++;
    if (page > 1) return olderPage;
    return messages;
  }

  String? lastSentText;
  @override
  Future<void> sendMessage(String conversationId, String content) async {
    lastSentText = content;
  }

  List<int>? lastSentImageBytes;
  @override
  Future<void> sendImage(String conversationId, List<int> bytes, String filename) async {
    lastSentImageBytes = bytes;
  }
}

/// Resolves a distinct conversation id and a distinct message list per
/// otherUserId, so the single app-wide [ChatController] can be driven through
/// two different conversations within one test.
class MultiConversationFakeChatService extends ChatService {
  MultiConversationFakeChatService(this.threads, {this.failFor});

  /// otherUserId -> that thread's messages.
  final Map<String, List<ChatItem>> threads;

  /// startConversation throws for this otherUserId (simulates a failed open).
  final String? failFor;

  /// Conversation ids that actually received a sent message.
  final List<String> sentToConversationIds = [];

  @override
  Future<String> startConversation(String otherUserId) async {
    if (otherUserId == failFor) throw Exception('Network unreachable');
    return 'conv-$otherUserId';
  }

  @override
  Future<List<ChatItem>> getMessages(String conversationId,
      {required String currentUserId, required bool isPro, int page = 1}) async {
    return threads[conversationId.replaceFirst('conv-', '')] ?? const [];
  }

  @override
  Future<void> sendMessage(String conversationId, String content) async {
    sentToConversationIds.add(conversationId);
  }
}

class FakeQuoteService extends QuoteService {
  String? lastAcceptedId;
  String? lastDeclinedId;
  double? lastSentPrice;

  @override
  Future<Map<String, dynamic>> sendQuote(String conversationId,
      {required double price, String? message, String? proposedAtIso, String? gigId, String? jobPostId}) async {
    lastSentPrice = price;
    return {'id': 'q-new', 'price': price.toString(), 'status': 'PENDING'};
  }

  @override
  Future<Map<String, dynamic>> acceptQuote(String quoteId) async {
    lastAcceptedId = quoteId;
    return {'id': quoteId, 'status': 'ACCEPTED'};
  }

  @override
  Future<Map<String, dynamic>> declineQuote(String quoteId) async {
    lastDeclinedId = quoteId;
    return {'id': quoteId, 'status': 'DECLINED'};
  }
}

void main() {
  test('open resolves the conversation and loads its messages', () async {
    final seedItem = ChatItem.text(fromClient: false, time: '10:00', text: 'Hi');
    final chatService = FakeChatService(messages: [seedItem]);
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());

    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    expect(chat.items.length, 1);
    expect(chat.items.first.text, 'Hi');
    expect(chat.isLoading, isFalse);
  });

  test('sendText calls ChatService.sendMessage and refreshes', () async {
    final chatService = FakeChatService();
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    await chat.sendText('Hello there');

    expect(chatService.lastSentText, 'Hello there');
    expect(chatService.getMessagesCallCount, 2); // once on open, once on the post-send refresh
  });

  test('sendQuote calls QuoteService.sendQuote with the given price and refreshes', () async {
    final chatService = FakeChatService();
    final quoteService = FakeQuoteService();
    final chat = ChatController(chatService: chatService, quoteService: quoteService);
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    await chat.sendQuote(price: 95);

    expect(quoteService.lastSentPrice, 95);
    expect(chatService.getMessagesCallCount, 2);
  });

  test('acceptQuote calls QuoteService.acceptQuote with the item refId and refreshes', () async {
    final chatService = FakeChatService();
    final quoteService = FakeQuoteService();
    final chat = ChatController(chatService: chatService, quoteService: quoteService);
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    final item = ChatItem(kind: ChatItemKind.quote, fromClient: false, time: '10:00', refId: 'q1', price: r'$95');
    await chat.acceptQuote(item);

    expect(quoteService.lastAcceptedId, 'q1');
    expect(chatService.getMessagesCallCount, 2);
  });

  test('declineQuote calls QuoteService.declineQuote with the item refId and refreshes', () async {
    final chatService = FakeChatService();
    final quoteService = FakeQuoteService();
    final chat = ChatController(chatService: chatService, quoteService: quoteService);
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    final item = ChatItem(kind: ChatItemKind.quote, fromClient: false, time: '10:00', refId: 'q1', price: r'$95');
    await chat.declineQuote(item);

    expect(quoteService.lastDeclinedId, 'q1');
    expect(chatService.getMessagesCallCount, 2);
  });

  test('sendImage calls ChatService.sendImage with the given bytes and refreshes', () async {
    final chatService = FakeChatService();
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    await chat.sendImage([1, 2, 3], 'photo.jpg');

    expect(chatService.lastSentImageBytes, [1, 2, 3]);
    expect(chatService.getMessagesCallCount, 2);
  });

  test('refresh before open is a no-op, not an error', () async {
    final chat = ChatController(chatService: FakeChatService(), quoteService: FakeQuoteService());
    await chat.refresh();
    expect(chat.items, isEmpty);
  });

  test('opening a second conversation replaces the first one\'s messages entirely', () async {
    final chatService = MultiConversationFakeChatService({
      'worker-a': [ChatItem.text(fromClient: false, time: '10:00', text: "A's message")],
      'worker-b': [ChatItem.text(fromClient: false, time: '11:00', text: "B's message")],
    });
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());

    await chat.open('worker-a', currentUserId: 'client-1', isPro: false);
    expect(chat.items.single.text, "A's message");

    await chat.open('worker-b', currentUserId: 'client-1', isPro: false);

    expect(chat.items.length, 1);
    expect(chat.items.single.text, "B's message");
    expect(chat.items.any((i) => i.text == "A's message"), isFalse);
  });

  test('open clears the previous conversation before resolving, so the stale messages are gone even while the new open is in flight', () async {
    final chatService = MultiConversationFakeChatService({
      'worker-a': [ChatItem.text(fromClient: false, time: '10:00', text: "A's message")],
      'worker-b': [ChatItem.text(fromClient: false, time: '11:00', text: "B's message")],
    });
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());
    await chat.open('worker-a', currentUserId: 'client-1', isPro: false);

    // Start B's open but do not await it — this is the window in which
    // ChatScreen would otherwise render A's messages under B's header.
    final pending = chat.open('worker-b', currentUserId: 'client-1', isPro: false);
    expect(chat.items, isEmpty);
    expect(chat.isLoading, isTrue);

    await pending;
    expect(chat.items.single.text, "B's message");
  });

  test('a failed open drops the previous conversation id, so a later send cannot leak into it', () async {
    final chatService = MultiConversationFakeChatService(
      {'worker-a': [ChatItem.text(fromClient: false, time: '10:00', text: "A's message")]},
      failFor: 'worker-b',
    );
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());

    await chat.open('worker-a', currentUserId: 'client-1', isPro: false);
    await chat.sendText('for A');
    expect(chatService.sentToConversationIds, ['conv-worker-a']);

    await chat.open('worker-b', currentUserId: 'client-1', isPro: false);
    expect(chat.items, isEmpty);
    expect(chat.errorMessage, 'Network unreachable');

    final sent = await chat.sendText('meant for B');

    expect(sent, isFalse);
    // Still only the one message from A's thread — nothing leaked into it.
    expect(chatService.sentToConversationIds, ['conv-worker-a']);
    expect(chat.errorMessage, ChatController.noConversationError);
  });

  test('sends before any open report failure instead of silently doing nothing', () async {
    final chat = ChatController(chatService: FakeChatService(), quoteService: FakeQuoteService());
    var notifications = 0;
    chat.addListener(() => notifications++);

    expect(await chat.sendText('hello'), isFalse);
    expect(chat.errorMessage, ChatController.noConversationError);
    expect(await chat.sendQuote(price: 95), isFalse);
    expect(await chat.sendImage([1, 2, 3], 'photo.jpg'), isFalse);
    expect(
        await chat.acceptQuote(
            ChatItem(kind: ChatItemKind.quote, fromClient: false, time: '10:00', refId: 'q1')),
        isFalse);
    expect(
        await chat.declineQuote(
            ChatItem(kind: ChatItemKind.quote, fromClient: false, time: '10:00', refId: 'q1')),
        isFalse);
    expect(notifications, 5); // every failure is observable, not silent
  });

  test('a successful send returns true', () async {
    final chat = ChatController(chatService: FakeChatService(), quoteService: FakeQuoteService());
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);

    expect(await chat.sendText('hi'), isTrue);
    expect(await chat.sendQuote(price: 95), isTrue);
    expect(await chat.sendImage([1], 'p.jpg'), isTrue);
  });

  test('loadOlder prepends earlier messages and stops once a short page comes back', () async {
    List<ChatItem> texts(int n, String p) => [for (var i = 0; i < n; i++) ChatItem.text(fromClient: true, time: '10:00', text: '$p$i')];
    final service = FakeChatService(messages: texts(50, 'new'))..olderPage = texts(3, 'old');
    final chat = ChatController(chatService: service, quoteService: FakeQuoteService());
    await chat.open('worker-1', currentUserId: 'client-1', isPro: false);
    expect(chat.hasOlder, isTrue);

    await chat.loadOlder();

    expect(chat.items.length, 53);
    expect(chat.items.first.text, 'old0');
    expect(chat.hasOlder, isFalse);
  });
}
