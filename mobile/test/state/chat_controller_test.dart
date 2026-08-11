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

  @override
  Future<String> startConversation(String otherUserId) async => conversationId;

  @override
  Future<List<ChatItem>> getMessages(String conversationId, {required String currentUserId, required bool isPro}) async {
    getMessagesCallCount++;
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
}
