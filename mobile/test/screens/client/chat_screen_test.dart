import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/client/chat_screen.dart';
import 'package:servlocal/services/chat_service.dart';
import 'package:servlocal/services/quote_service.dart';
import 'package:servlocal/state/app_state.dart';

/// Returns a fixed set of already-mapped [ChatItem]s, so a quote card can be
/// put on screen without going through the real API mapping.
class _SeededChatService extends ChatService {
  _SeededChatService(this.seeded);
  final List<ChatItem> seeded;

  @override
  Future<String> startConversation(String otherUserId) async => 'conv-1';

  @override
  Future<List<ChatItem>> getMessages(String conversationId,
          {required String currentUserId, required bool isPro, int page = 1}) async =>
      seeded;
}

/// Never resolves a conversation — the shape of a chat whose open() failed,
/// where the composer is still live but has nowhere to send to.
class _FailingChatService extends ChatService {
  @override
  Future<String> startConversation(String otherUserId) async =>
      throw Exception('Network unreachable');

  @override
  Future<List<ChatItem>> getMessages(String conversationId,
          {required String currentUserId, required bool isPro, int page = 1}) async =>
      const [];
}

class _StubQuoteService extends QuoteService {
  @override
  Future<Map<String, dynamic>> acceptQuote(String quoteId) async =>
      {'id': quoteId, 'status': 'ACCEPTED'};

  @override
  Future<Map<String, dynamic>> declineQuote(String quoteId) async =>
      {'id': quoteId, 'status': 'DECLINED'};
}

ChatItem _quote({required bool fromClient, required String status, DateTime? proposedAt}) {
  return ChatItem(
    kind: ChatItemKind.quote,
    fromClient: fromClient,
    time: '10:00',
    title: 'Kitchen sink leak repair',
    price: r'$95',
    date: proposedAt == null ? '' : '8/15/2026 at 2:30 PM',
    proposedAt: proposedAt,
    refId: 'q1',
    quoteStatus: status,
    accepted: status == 'ACCEPTED',
  );
}

Widget _buildTestWidget({
  Object? arguments,
  ChatController? chat,
  BookingController? booking,
  UserRole role = UserRole.client,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => SessionState()
          ..adopt(AppUser(name: 'Test User', email: 'test@example.com', role: role)),
      ),
      ChangeNotifierProvider(create: (_) => chat ?? ChatController()),
      ChangeNotifierProvider(create: (_) => booking ?? BookingController()),
      ChangeNotifierProvider(create: (_) => AddressController()),
    ],
    child: MaterialApp(
      onGenerateRoute: (settings) => MaterialPageRoute(
        settings: RouteSettings(arguments: arguments),
        builder: (_) => const ChatScreen(),
      ),
    ),
  );
}

const _chatArgs = {'otherUserId': 'worker-42', 'partnerName': 'Sarah Chen'};

void main() {
  testWidgets('ChatScreen opened with otherUserId and partnerName shows that name in the header',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {
      'otherUserId': 'worker-42',
      'partnerName': 'Sarah Chen',
    }));
    await tester.pump();

    expect(find.text('Sarah Chen'), findsOneWidget);
  });

  testWidgets('ChatScreen opened without otherUserId shows the conversation-unavailable state, not a crash',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {'partner': 'Legacy Name'}));
    await tester.pump();

    expect(find.text('Conversation unavailable'), findsOneWidget);
  });

  testWidgets('ChatScreen opened with no arguments at all shows the conversation-unavailable state',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump();

    expect(find.text('Conversation unavailable'), findsOneWidget);
  });

  testWidgets('a client recipient of a pending quote sees Accept', (tester) async {
    final chat = ChatController(
      chatService: _SeededChatService([_quote(fromClient: false, status: 'PENDING')]),
      quoteService: _StubQuoteService(),
    );
    await tester.pumpWidget(_buildTestWidget(arguments: _chatArgs, chat: chat));
    await tester.pump();
    await tester.pump();

    expect(find.text('✓ Accept Quote'), findsOneWidget);
  });

  testWidgets('a worker recipient of a pending quote never sees Accept', (tester) async {
    // Quote sent by the client (fromClient: true), viewed by the worker.
    final chat = ChatController(
      chatService: _SeededChatService([_quote(fromClient: true, status: 'PENDING')]),
      quoteService: _StubQuoteService(),
    );
    await tester.pumpWidget(
        _buildTestWidget(arguments: _chatArgs, chat: chat, role: UserRole.pro));
    await tester.pump();
    await tester.pump();

    // Accepting would 400 on booking creation and strand the quote as
    // permanently ACCEPTED — the worker gets an explanation instead.
    expect(find.text('✓ Accept Quote'), findsNothing);
    expect(find.text('The client accepts this from their side'), findsOneWidget);
  });

  testWidgets('an accepted quote offers the client a Continue to booking retry', (tester) async {
    final chat = ChatController(
      chatService: _SeededChatService([_quote(fromClient: false, status: 'ACCEPTED')]),
      quoteService: _StubQuoteService(),
    );
    await tester.pumpWidget(_buildTestWidget(arguments: _chatArgs, chat: chat));
    await tester.pump();
    await tester.pump();

    expect(find.text('✓ Accepted'), findsOneWidget);
    expect(find.text('Continue to booking'), findsOneWidget);
  });

  testWidgets('an accepted quote offers a worker no Continue to booking retry', (tester) async {
    final chat = ChatController(
      chatService: _SeededChatService([_quote(fromClient: true, status: 'ACCEPTED')]),
      quoteService: _StubQuoteService(),
    );
    await tester.pumpWidget(
        _buildTestWidget(arguments: _chatArgs, chat: chat, role: UserRole.pro));
    await tester.pump();
    await tester.pump();

    expect(find.text('✓ Accepted'), findsOneWidget);
    expect(find.text('Continue to booking'), findsNothing);
  });

  testWidgets('accepting a quote carries its proposed date into the booking draft as a real DateTime',
      (tester) async {
    final proposed = DateTime(2026, 8, 15, 14, 30);
    final chat = ChatController(
      chatService: _SeededChatService([
        _quote(fromClient: false, status: 'PENDING', proposedAt: proposed),
      ]),
      quoteService: _StubQuoteService(),
    );
    final booking = BookingController(initialBookings: []);
    await tester
        .pumpWidget(_buildTestWidget(arguments: _chatArgs, chat: chat, booking: booking));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('✓ Accept Quote'));
    await tester.pump();
    await tester.pump();

    expect(booking.draft.quoteId, 'q1');
    expect(booking.draft.dateLabel, '8/15/2026 at 2:30 PM');
    // The label alone would be keyword-parsed into "tomorrow" by submitBooking.
    expect(booking.draft.selectedDateTime, proposed);
  });

  testWidgets('a send that cannot go through keeps the typed text and shows an error',
      (tester) async {
    final chat = ChatController(
      chatService: _FailingChatService(),
      quoteService: _StubQuoteService(),
    );
    await tester.pumpWidget(_buildTestWidget(arguments: _chatArgs, chat: chat));
    await tester.pump();
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'this must not vanish');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump();

    // The message had nowhere to go — the user must not silently lose it...
    expect(find.text('this must not vanish'), findsOneWidget);
    // ...and the failure must be visible rather than a silent no-op.
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('the Continue to booking retry repopulates the draft without re-accepting',
      (tester) async {
    final proposed = DateTime(2026, 8, 15, 14, 30);
    final chat = ChatController(
      chatService: _SeededChatService([
        _quote(fromClient: false, status: 'ACCEPTED', proposedAt: proposed),
      ]),
      quoteService: _StubQuoteService(),
    );
    final booking = BookingController(initialBookings: []);
    await tester
        .pumpWidget(_buildTestWidget(arguments: _chatArgs, chat: chat, booking: booking));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Continue to booking'));
    await tester.pump();
    await tester.pump();

    expect(booking.draft.quoteId, 'q1');
    expect(booking.draft.selectedDateTime, proposed);
  });
}
