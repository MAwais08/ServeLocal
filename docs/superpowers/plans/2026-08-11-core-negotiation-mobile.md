# Core Booking/Negotiation Flow — Mobile Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire the mobile chat screen onto the real backend chat/quote API (currently 100% mock), collapse the "Send a quote"/"Propose appointment" composer into one honest "Send a quote" flow, make accepting a quote flow into the existing booking-confirm screen, and fix `job_offers_screen.dart`'s accept handler — which the backend plan (`2026-08-10-core-negotiation-backend.md`) silently broke by changing `acceptOffer` to create a `Quote` instead of a `Booking`.

**Architecture:** `chat_screen.dart` is entered with `{otherUserId, partnerName, partnerTrade?}` instead of `{partner: <name>}` — every call site already has a real id in scope except worker-side screens messaging a client, where `Booking` gains a `clientId` field to close that gap. `ChatController` stops being an in-memory mock (`Map<String, List<ChatItem>>` keyed by name) and becomes real-backed: it resolves a conversation via `POST /conversations/start`, fetches/sends messages and quotes through `ChatService`/`QuoteService`, and re-fetches after every mutation (REST/polling, no auto-timer — matches the rest of the app's fetch-on-action pattern). Accepting a quote populates `BookingController.draft` (price, `quoteId`) and navigates to the *existing* `booking_confirm_screen.dart` — no new screen, since that screen is already 100% driven by the draft with no route-argument coupling. `job_offers_screen.dart`'s accept handler drops its fake-`Booking`-reconstruction/`loadBookings()`-matching heuristic entirely and just opens the conversation with the worker, where the auto-created quote (from the backend's `acceptOffer`) appears as a card to explicitly accept — same mechanism as any other quote, no special-casing.

**Tech Stack:** Flutter/Dart, `provider` for state, `http` via the existing `ApiClient` wrapper, `flutter_test` widget/unit tests.

**Design doc:** `docs/superpowers/specs/2026-08-10-core-negotiation-flow-design.md`'s "Mobile Impact" section for the original intent. Two deliberate refinements made during planning, beyond what that section specified:
1. The backend `Quote` model has no `estimatedMinutes`/title-like field — only `price`, `proposedAt`, `message`. The old mock composer's separate "Service" title + "Estimated time" chips have no backend home, so this plan drops "Estimated time" entirely and repurposes "Service" into an optional free-text description that maps to `Quote.message` — nothing is faked or silently dropped after being collected.
2. The old `_composeAppointment` sheet's date/time pills were hardcoded literal strings ("Wed, May 27") with no year, harmless as long as they only fed the mock — but wrong once they'd produce a real `proposedAt` ISO timestamp. This plan replaces them with Flutter's built-in `showDatePicker`/`showTimePicker` for the optional date/time field, which is simpler than reinventing a custom picker (that polish belongs to Phase 4 / UI-consistency, not this plan) and is always correct.

## Global Constraints

- Every new service class follows `ChatService`/`BookingService`'s existing pattern exactly: `final ApiClient _api; ServiceName({ApiClient? api}) : _api = api ?? ApiClient();`. Never construct `http` calls directly — always through `ApiClient.get/post/patch/delete/postMultipart`.
- `ApiClient`'s auth token is a static shared field (`ApiClient.setSharedToken`) — every service picks it up automatically with zero extra wiring. Never thread a token through manually.
- Test convention: a `class FakeApiClient extends ApiClient` overriding only the methods a test needs, returning canned responses — see `mobile/test/services/booking_service_test.dart` for the exact pattern. Every new/changed service and controller gets tests in this style.
- `flutter analyze` must report 0 issues after every task (this repo's baseline is 0 issues — don't introduce new ones). Run it after each task's code changes, before running tests.
- Don't touch `messages_screen.dart` (the conversation inbox list) — it stays fully mock, explicitly deferred to Phase 2 per the agreed roadmap. `chat_screen.dart` must degrade gracefully (not crash) when opened without a real `otherUserId`, since that screen's tap-through is the one remaining caller that can't supply one yet.
- Don't touch the raw `TextField` in the chat composer or any other `SL.*` design-token deviations — that's Phase 4 (UI consistency) scope, not this plan's job.
- No auto-polling/timer-based chat refresh — matches the rest of the app's fetch-on-action pattern (fetch on open, re-fetch after sending/accepting/declining). Not a regression: the old mock screen didn't refresh from any external source either.

---

## Task 1: Model & service foundation

**Files:**
- Modify: `mobile/lib/models/models.dart` (`Booking`, `BookingDraft`, `ChatItem`/`ChatItemKind`)
- Modify: `mobile/lib/services/booking_service.dart` (`createBooking`)
- Modify: `mobile/lib/state/app_state.dart` (`BookingController.submitBooking`)
- Create: `mobile/lib/services/quote_service.dart`
- Test: `mobile/test/models_test.dart` (extend), `mobile/test/services/quote_service_test.dart` (create)

**Interfaces:**
- Produces: `Booking.clientId` (String, parsed from the backend's `client.id`). `BookingDraft.quoteId` (String?). `BookingService.createBooking(..., {String? quoteId})`. `ChatItem` gains `refId` (String, the backend `Quote.id`), `quoteStatus` (String?), `imageUrl` (String?, replaces `imageBytes` — see rationale above), a `closed` getter (`quoteStatus == 'DECLINED' || quoteStatus == 'SUPERSEDED'`); loses `estTime`, `timeRange`, `address` fields and the `appointment` enum value entirely. `QuoteService` with `sendQuote`, `acceptQuote`, `declineQuote`. Every later task depends on these exact names.

- [ ] **Step 1: Write the failing tests**

Add to `mobile/test/models_test.dart`, inside the existing `group('Booking.fromJson', ...)` block (after the `'leaves scheduledAt null...'` test):

```dart
    test('parses the client id from the nested client object', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
        'client': {'id': 'client-42', 'fullName': 'Jenna Torres'},
      });

      expect(booking.clientId, 'client-42');
      expect(booking.clientName, 'Jenna Torres');
    });

    test('clientId defaults to empty string when the payload has no client object', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
      });

      expect(booking.clientId, '');
    });
```

Add a new top-level `group` at the end of the file (before the final closing brace of `main()`):

```dart
  group('ChatItem quote status', () {
    test('closed is true for DECLINED and SUPERSEDED, false otherwise', () {
      ChatItem quoteWith(String status) => ChatItem(
            kind: ChatItemKind.quote,
            fromClient: true,
            time: 'Just now',
            price: r'$95',
            refId: 'q1',
            quoteStatus: status,
          );

      expect(quoteWith('PENDING').closed, isFalse);
      expect(quoteWith('ACCEPTED').closed, isFalse);
      expect(quoteWith('DECLINED').closed, isTrue);
      expect(quoteWith('SUPERSEDED').closed, isTrue);
    });
  });
```

Create `mobile/test/services/quote_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/quote_service.dart';

class FakeApiClient extends ApiClient {
  dynamic mockResponse;
  FakeApiClient(this.mockResponse);

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async => mockResponse;
}

void main() {
  test('sendQuote posts to /conversations/:id/quotes and returns the decoded quote', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'price': '95', 'status': 'PENDING'}));
    final result = await service.sendQuote('conv-1', price: 95);
    expect(result['id'], 'q1');
  });

  test('acceptQuote posts to /quotes/:id/accept', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'status': 'ACCEPTED'}));
    final result = await service.acceptQuote('q1');
    expect(result['status'], 'ACCEPTED');
  });

  test('declineQuote posts to /quotes/:id/decline', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'status': 'DECLINED'}));
    final result = await service.declineQuote('q1');
    expect(result['status'], 'DECLINED');
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/models_test.dart test/services/quote_service_test.dart`
Expected: FAIL — `Booking.clientId`, `ChatItem.refId`/`quoteStatus`/`closed`, and `QuoteService` don't exist yet (compile errors).

- [ ] **Step 3: Add `Booking.clientId`**

In `mobile/lib/models/models.dart`, in the `Booking` constructor (currently starts at line 139), change:

```dart
    this.clientName = 'Client',
    this.clientInitials = 'C',
```

to:

```dart
    this.clientId = '',
    this.clientName = 'Client',
    this.clientInitials = 'C',
```

In `Booking.fromJson` (currently starts at line 158), the `clientObj` line (currently line 195) already reads `json['client']` — change:

```dart
    final clientObj = json['client'] as Map<String, dynamic>?;
    final cName = clientObj?['fullName'] as String? ?? json['clientName'] as String? ?? 'Client';
```

to:

```dart
    final clientObj = json['client'] as Map<String, dynamic>?;
    final cId = clientObj?['id'] as String? ?? '';
    final cName = clientObj?['fullName'] as String? ?? json['clientName'] as String? ?? 'Client';
```

In the `Booking(...)` construction inside `fromJson` (currently starting line 215), add `clientId: cId,` alongside the existing `clientName: cName,` line:

```dart
      clientName: cName,
      clientInitials: cInitials,
```

to:

```dart
      clientId: cId,
      clientName: cName,
      clientInitials: cInitials,
```

Add the field declaration next to the existing `clientName`/`clientInitials` fields (currently lines 305-306):

```dart
  final String clientName;
  final String clientInitials;
```

to:

```dart
  final String clientId;
  final String clientName;
  final String clientInitials;
```

- [ ] **Step 4: Add `BookingDraft.quoteId`**

In `mobile/lib/models/models.dart`, in `class BookingDraft` (currently lines 103-120), add the field after `address`:

```dart
  String address = '142 Market St, San Francisco';
```

to:

```dart
  String address = '142 Market St, San Francisco';
  String? quoteId;
```

- [ ] **Step 5: Redesign `ChatItem`/`ChatItemKind`**

In `mobile/lib/models/models.dart`, replace the entire block from `enum ChatItemKind { text, quote, appointment, image }` (currently line 588) through the end of the `ChatItem` class (currently line 649, just before `enum AddressKind`) with:

```dart
enum ChatItemKind { text, quote, image }

/// A single item in a chat conversation, mapped from the real backend
/// `Message`/`Quote` API by [ChatService]/[QuoteController's mapping logic] —
/// see chat_service.dart. [fromClient] means "sent by whoever is playing the
/// client role in this conversation" (not "sent by me"); each screen decides
/// whether an item reads as "mine" by comparing it against the viewer's own
/// role, so the same thread renders correctly from both sides.
class ChatItem {
  ChatItem({
    required this.kind,
    required this.fromClient,
    required this.time,
    this.text = '',
    this.title = '',
    this.price = '',
    this.date = '',
    this.refId = '',
    this.quoteStatus,
    this.accepted = false,
    this.imageUrl,
  });

  ChatItem.text({required this.fromClient, required this.time, required this.text})
      : kind = ChatItemKind.text,
        title = '',
        price = '',
        date = '',
        refId = '',
        quoteStatus = null,
        accepted = false,
        imageUrl = null;

  ChatItem.image({required this.fromClient, required this.time, required this.imageUrl})
      : kind = ChatItemKind.image,
        text = '',
        title = '',
        price = '',
        date = '',
        refId = '',
        quoteStatus = null,
        accepted = false;

  final ChatItemKind kind;
  final bool fromClient;
  final String time;
  final String text; // text message body
  final String title; // quote: optional freeform description (backend Quote.message)
  final String price; // quote: e.g. $95
  final String date; // quote: formatted proposed date/time, empty if none was set
  final String refId; // quote: the backend Quote id, used to accept/decline via the API
  final String? quoteStatus; // PENDING | ACCEPTED | DECLINED | SUPERSEDED, null for non-quote items
  bool accepted; // true once quoteStatus == ACCEPTED
  final String? imageUrl; // shared photo, fetched from the backend (Cloudinary URL)

  bool get closed => quoteStatus == 'DECLINED' || quoteStatus == 'SUPERSEDED';
}
```

- [ ] **Step 6: Extend `BookingService.createBooking` with an optional `quoteId`**

In `mobile/lib/services/booking_service.dart`, change:

```dart
  Future<Booking> createBooking({
    required String workerId,
    required String scheduledAt,
    required String address,
    required String description,
    double? finalAmount,
    String? photoUrl,
  }) async {
    final res = await _api.post('/bookings', {
      'workerId': workerId,
      'scheduledAt': scheduledAt,
      'address': address,
      'description': description,
      if (finalAmount != null) 'finalAmount': finalAmount,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }
```

to:

```dart
  Future<Booking> createBooking({
    required String workerId,
    required String scheduledAt,
    required String address,
    required String description,
    double? finalAmount,
    String? photoUrl,
    String? quoteId,
  }) async {
    final res = await _api.post('/bookings', {
      'workerId': workerId,
      'scheduledAt': scheduledAt,
      'address': address,
      'description': description,
      if (finalAmount != null) 'finalAmount': finalAmount,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
      if (quoteId != null && quoteId.isNotEmpty) 'quoteId': quoteId,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }
```

- [ ] **Step 7: Pass `quoteId` through `BookingController.submitBooking`**

In `mobile/lib/state/app_state.dart`, in `submitBooking` (currently lines 374-470), change:

```dart
      Booking newBooking = await _bookingService.createBooking(
        workerId: workerId,
        scheduledAt: scheduledAtIso,
        address: draft.address.isNotEmpty ? draft.address : '123 Main St, San Francisco',
        description: draft.description.isNotEmpty
            ? draft.description
            : (draft.issueType.isNotEmpty ? draft.issueType : 'General Repair Service'),
        finalAmount: draft.total,
      );
```

to:

```dart
      Booking newBooking = await _bookingService.createBooking(
        workerId: workerId,
        scheduledAt: scheduledAtIso,
        address: draft.address.isNotEmpty ? draft.address : '123 Main St, San Francisco',
        description: draft.description.isNotEmpty
            ? draft.description
            : (draft.issueType.isNotEmpty ? draft.issueType : 'General Repair Service'),
        finalAmount: draft.total,
        quoteId: draft.quoteId,
      );
```

- [ ] **Step 8: Create `QuoteService`**

Create `mobile/lib/services/quote_service.dart`:

```dart
import 'api_client.dart';

class QuoteService {
  final ApiClient _api;

  QuoteService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Map<String, dynamic>> sendQuote(
    String conversationId, {
    required double price,
    String? message,
    String? proposedAtIso,
    String? gigId,
    String? jobPostId,
  }) async {
    final res = await _api.post('/conversations/$conversationId/quotes', {
      'price': price,
      if (message != null && message.isNotEmpty) 'message': message,
      if (proposedAtIso != null) 'proposedAt': proposedAtIso,
      if (gigId != null && gigId.isNotEmpty) 'gigId': gigId,
      if (jobPostId != null && jobPostId.isNotEmpty) 'jobPostId': jobPostId,
    });
    return res as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> acceptQuote(String quoteId) async {
    final res = await _api.post('/quotes/$quoteId/accept', {});
    return res as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> declineQuote(String quoteId) async {
    final res = await _api.post('/quotes/$quoteId/decline', {});
    return res as Map<String, dynamic>;
  }
}
```

- [ ] **Step 9: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues. If anything else in the codebase still references `ChatItem.estTime`/`.timeRange`/`.address`/`.imageBytes` or `ChatItemKind.appointment`, `flutter analyze` will surface it as a compile error here — do not proceed until clean. (These will legitimately still be broken in `chat_screen.dart` and `app_state.dart`'s `ChatController` until Tasks 2-4 — if analyze only flags those two files, that's expected and will be fixed by later tasks; if it flags anything else, stop and report.)

Run: `cd mobile && flutter test test/models_test.dart test/services/quote_service_test.dart`
Expected: PASS (all tests, existing and new).

- [ ] **Step 10: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/services/booking_service.dart mobile/lib/services/quote_service.dart mobile/lib/state/app_state.dart mobile/test/models_test.dart mobile/test/services/quote_service_test.dart
git commit -m "feat: add Booking.clientId, BookingDraft.quoteId, and QuoteService for gig/job negotiation"
```

---

## Task 2: Real `ChatService`

**Files:**
- Modify: `mobile/lib/services/chat_service.dart`
- Test: `mobile/test/services/chat_service_test.dart` (create — no existing file)

**Interfaces:**
- Consumes: `ChatItem`/`ChatItemKind` from Task 1.
- Produces: `ChatService.startConversation(String otherUserId) → Future<String>` (the resolved conversation id). `ChatService.getMessages(String conversationId, {required String currentUserId, required bool isPro}) → Future<List<ChatItem>>` (replaces the old `{required bool isClient}` signature). `ChatService.sendImage(String conversationId, List<int> bytes, String filename) → Future<void>`. Task 3's `ChatController` calls all three plus the existing `sendMessage`/`getConversations` (both already correct, untouched).

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/services/chat_service_test.dart`:

```dart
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
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/services/chat_service_test.dart`
Expected: FAIL — `startConversation` doesn't exist, `getMessages`'s signature doesn't match (`isClient` vs `currentUserId`/`isPro`).

- [ ] **Step 3: Rewrite `chat_service.dart`**

Replace the entire content of `mobile/lib/services/chat_service.dart` with:

```dart
import '../models/models.dart';
import 'api_client.dart';

class ChatService {
  final ApiClient _api;

  ChatService({ApiClient? api}) : _api = api ?? ApiClient();

  /// Idempotent get-or-create — always returns the same conversation id for
  /// a given pair of users, matching the backend's POST /conversations/start.
  Future<String> startConversation(String otherUserId) async {
    final res = await _api.post('/conversations/start', {'otherUserId': otherUserId});
    return (res as Map<String, dynamic>)['id'] as String;
  }

  Future<List<Map<String, dynamic>>> getConversations() async {
    final res = await _api.get('/conversations');
    if (res is Map<String, dynamic> && res['conversations'] is List) {
      return (res['conversations'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  /// [currentUserId] and [isPro] describe the *viewer* — used to compute each
  /// message's [ChatItem.fromClient] ("sent by whoever plays the client role
  /// in this conversation") from the backend's plain [senderId], since a
  /// two-participant conversation has exactly one client and one worker: if
  /// the viewer sent it, fromClient is simply !isPro; if the other
  /// participant sent it, fromClient is isPro (they must be playing the
  /// opposite role).
  Future<List<ChatItem>> getMessages(
    String conversationId, {
    required String currentUserId,
    required bool isPro,
  }) async {
    final res = await _api.get('/conversations/$conversationId/messages');
    if (res is Map<String, dynamic> && res['messages'] is List) {
      final list = res['messages'] as List;
      return list
          .map((item) => _toChatItem(item as Map<String, dynamic>, currentUserId: currentUserId, isPro: isPro))
          .toList();
    }
    return [];
  }

  ChatItem _toChatItem(Map<String, dynamic> map, {required String currentUserId, required bool isPro}) {
    final senderId = map['senderId'] as String? ?? '';
    final fromClient = senderId == currentUserId ? !isPro : isPro;
    final createdAt = map['createdAt'] as String? ?? '';
    final timeStr = createdAt.length >= 16 ? createdAt.substring(11, 16) : 'Just now';

    final quote = map['quote'] as Map<String, dynamic>?;
    if (quote != null) {
      final priceNum = double.tryParse(quote['price'].toString()) ?? 0;
      var dateLabel = '';
      final proposedAt = quote['proposedAt'] as String?;
      if (proposedAt != null && proposedAt.isNotEmpty) {
        try {
          final dt = DateTime.parse(proposedAt).toLocal();
          final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
          final period = dt.hour >= 12 ? 'PM' : 'AM';
          final minute = dt.minute.toString().padLeft(2, '0');
          dateLabel = '${dt.month}/${dt.day}/${dt.year} at $hour:$minute $period';
        } catch (_) {}
      }
      return ChatItem(
        kind: ChatItemKind.quote,
        fromClient: fromClient,
        time: timeStr,
        title: quote['message'] as String? ?? '',
        price: '\$${priceNum.toStringAsFixed(0)}',
        date: dateLabel,
        refId: quote['id'] as String? ?? '',
        quoteStatus: quote['status'] as String?,
        accepted: quote['status'] == 'ACCEPTED',
      );
    }

    final imageUrl = map['imageUrl'] as String?;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ChatItem.image(fromClient: fromClient, time: timeStr, imageUrl: imageUrl);
    }

    final content = map['content'] as String? ?? '';
    return ChatItem.text(fromClient: fromClient, time: timeStr, text: content);
  }

  Future<void> sendMessage(String conversationId, String content) async {
    await _api.post('/conversations/$conversationId/messages', {'content': content});
  }

  Future<void> sendImage(String conversationId, List<int> bytes, String filename) async {
    await _api.postMultipart('/conversations/$conversationId/messages/image', 'file', bytes, filename);
  }
}
```

- [ ] **Step 4: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: same as Task 1 Step 9 — `chat_screen.dart` and `app_state.dart`'s `ChatController` will still be broken (fixed in Tasks 3-4); nothing else should newly break.

Run: `cd mobile && flutter test test/services/chat_service_test.dart`
Expected: PASS (all 6 tests).

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/services/chat_service.dart mobile/test/services/chat_service_test.dart
git commit -m "feat: wire ChatService to the real conversations/messages/quotes API"
```

---

## Task 3: Rewrite `ChatController` to be real-backed

**Files:**
- Modify: `mobile/lib/state/app_state.dart` (`ChatController`, remove `BookingController.confirmFromChat`)
- Test: `mobile/test/state/chat_controller_test.dart` (rewrite entirely)

**Interfaces:**
- Consumes: `ChatService`/`QuoteService` from Tasks 1-2.
- Produces: `ChatController({ChatService? chatService, QuoteService? quoteService})`. `Future<void> open(String otherUserId, {required String currentUserId, required bool isPro})`. `List<ChatItem> get items`. `bool isLoading`. `String? errorMessage`. `Future<void> refresh()`. `Future<void> sendText(String text)`. `Future<void> sendQuote({required double price, String? message, String? proposedAtIso})`. `Future<void> acceptQuote(ChatItem item)`. `Future<void> declineQuote(ChatItem item)`. `Future<void> sendImage(List<int> bytes, String filename)`. Task 4's `chat_screen.dart` calls every one of these by exactly this name/signature.

- [ ] **Step 1: Write the failing tests**

Replace the entire content of `mobile/test/state/chat_controller_test.dart` with:

```dart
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
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/state/chat_controller_test.dart`
Expected: FAIL — `ChatController`'s current constructor/API (`activeThread`, `thread(partner)`, `open(partner)` returning nothing but taking a bare String) doesn't match.

- [ ] **Step 3: Rewrite `ChatController`**

In `mobile/lib/state/app_state.dart`, replace the entire `ChatController` class (currently lines 1175-1290, from `class ChatController extends ChangeNotifier {` through its closing `}` right before `/// App-wide preferences...`) with:

```dart
class ChatController extends ChangeNotifier {
  final ChatService _chatService;
  final QuoteService _quoteService;

  ChatController({ChatService? chatService, QuoteService? quoteService})
      : _chatService = chatService ?? ChatService(),
        _quoteService = quoteService ?? QuoteService();

  String? _conversationId;
  String? _currentUserId;
  bool _isPro = false;
  List<ChatItem> _items = [];
  bool isLoading = false;
  String? errorMessage;

  List<ChatItem> get items => List.unmodifiable(_items);

  Future<void> open(String otherUserId, {required String currentUserId, required bool isPro}) async {
    _currentUserId = currentUserId;
    _isPro = isPro;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _conversationId = await _chatService.startConversation(otherUserId);
      await _loadMessages();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadMessages() async {
    final id = _conversationId;
    final userId = _currentUserId;
    if (id == null || userId == null) return;
    _items = await _chatService.getMessages(id, currentUserId: userId, isPro: _isPro);
  }

  Future<void> refresh() async {
    if (_conversationId == null) return;
    try {
      await _loadMessages();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      notifyListeners();
    }
  }

  Future<void> sendText(String text) async {
    final id = _conversationId;
    if (id == null) return;
    await _chatService.sendMessage(id, text);
    await refresh();
  }

  Future<void> sendQuote({required double price, String? message, String? proposedAtIso}) async {
    final id = _conversationId;
    if (id == null) return;
    await _quoteService.sendQuote(id, price: price, message: message, proposedAtIso: proposedAtIso);
    await refresh();
  }

  Future<void> acceptQuote(ChatItem item) async {
    await _quoteService.acceptQuote(item.refId);
    await refresh();
  }

  Future<void> declineQuote(ChatItem item) async {
    await _quoteService.declineQuote(item.refId);
    await refresh();
  }

  Future<void> sendImage(List<int> bytes, String filename) async {
    final id = _conversationId;
    if (id == null) return;
    await _chatService.sendImage(id, bytes, filename);
    await refresh();
  }
}
```

Add the two new imports near the top of `app_state.dart`, alongside the existing `services/*.dart` imports (find the line importing `chat_service.dart` if present, or add next to `booking_service.dart`'s import):

```dart
import '../services/chat_service.dart';
import '../services/quote_service.dart';
```

(If `chat_service.dart` is already imported for some other reason, don't duplicate the import line — just add `quote_service.dart`.)

- [ ] **Step 4: Remove `BookingController.confirmFromChat`**

In `mobile/lib/state/app_state.dart`, delete the entire `confirmFromChat` method (currently lines 812-833, from `Booking confirmFromChat({` through its closing `}` right before `static double _feeFor(Pro pro) =>`). It's dead code once Task 4 rewires the accept flow to go through `BookingController.draft` + `submitBooking` instead.

- [ ] **Step 5: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: `chat_screen.dart` will now show real compile errors (it still calls the old `ChatController` API) — that's expected, fixed in Task 4. Confirm no *other* file is newly broken.

Run: `cd mobile && flutter test test/state/chat_controller_test.dart`
Expected: PASS (all 7 tests).

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/test/state/chat_controller_test.dart
git commit -m "feat: rewire ChatController onto the real chat/quote API, remove the mock thread store"
```

---

## Task 4: Rewrite `chat_screen.dart`

**Files:**
- Modify: `mobile/lib/screens/client/chat_screen.dart`
- Test: `mobile/test/screens/client/chat_screen_test.dart` (rewrite entirely)

**Interfaces:**
- Consumes: `ChatController`/`BookingController`/`SessionState`/`AddressController` from `state/app_state.dart`; `ChatItem`/`ChatItemKind`/`Pro` from `models/models.dart`; `Routes.bookingConfirm` (existing route, unchanged).
- Produces: `ChatScreen` now reads `{otherUserId, partnerName, partnerTrade?}` from route arguments instead of `{partner}`. This is what every navigation call site in Task 5 must send.

- [ ] **Step 1: Write the failing tests**

Replace the entire content of `mobile/test/screens/client/chat_screen_test.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/chat_screen.dart';
import 'package:servlocal/state/app_state.dart';

Widget _buildTestWidget({Object? arguments}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider(create: (_) => ChatController()),
      ChangeNotifierProvider(create: (_) => BookingController()),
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
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/screens/client/chat_screen_test.dart`
Expected: FAIL — the current screen still reads `args['partner']` and always falls back to a hardcoded name, so it never shows "Conversation unavailable" and doesn't yet show "Sarah Chen" from `partnerName`.

- [ ] **Step 3: Rewrite `chat_screen.dart`**

Replace the entire content of `mobile/lib/screens/client/chat_screen.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 05 — Chat. One real conversation per pair of users, resolved via
/// [ChatController.open] from the [otherUserId] the caller supplies (see
/// Task 5's navigation call sites). Either side can send a price quote from
/// the composer's "+" menu; the recipient accepting one hands off to the
/// booking-confirm flow via [BookingController.draft].
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  bool _initialized = false;
  String? _otherUserId;
  String _partnerName = 'User';
  String? _partnerTrade;

  final _composer = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map) {
        _otherUserId = args['otherUserId'] as String?;
        _partnerName = (args['partnerName'] as String?) ?? 'User';
        _partnerTrade = args['partnerTrade'] as String?;
      }
      _initialized = true;
      final id = _otherUserId;
      if (id != null && id.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final session = context.read<SessionState>();
          context
              .read<ChatController>()
              .open(id, currentUserId: session.user?.id ?? '', isPro: session.isPro);
        });
      }
    }
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    _composer.clear();
    try {
      await context.read<ChatController>().sendText(text);
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Failed to send: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline);
    }
  }

  String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    return parts.length == 1
        ? parts.first.substring(0, 1).toUpperCase()
        : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  Future<void> _accept(ChatItem item) async {
    try {
      await context.read<ChatController>().acceptQuote(item);
      if (!mounted) return;
      final session = context.read<SessionState>();
      final booking = context.read<BookingController>();
      final pro = Pro(
        id: _otherUserId ?? '',
        name: _partnerName,
        initials: _initialsOf(_partnerName),
        gradient: session.isPro ? SL.avatarOrange : SL.avatarTeal,
        trade: _partnerTrade ?? 'Service Pro',
        rating: '0.0',
        reviews: '0 reviews',
        distance: '',
        response: '',
        price: item.price,
        bio: '',
      );
      booking.startFor(pro);
      booking.update((d) {
        d.issueType = item.title.isNotEmpty ? item.title : 'Service visit';
        d.description = item.title;
        d.visitFee = double.tryParse(item.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
        d.repairEst = 0;
        d.quoteId = item.refId;
        d.address = context.read<AddressController>().defaultAddress?.line ?? d.address;
        if (item.date.isNotEmpty) d.dateLabel = item.date;
      });
      Navigator.pushNamed(context, Routes.bookingConfirm);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Failed to accept: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline);
    }
  }

  Future<void> _decline(ChatItem item) async {
    try {
      await context.read<ChatController>().declineQuote(item);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Failed to decline: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final chat = context.watch<ChatController>();
    final items = chat.items;
    final partnerInitials = _initialsOf(_partnerName);
    final partnerGradient = isPro ? SL.avatarOrange : SL.avatarTeal;
    final partnerFirst = _partnerName.split(' ').first;
    final hasConversation = _otherUserId != null && _otherUserId!.isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _header(context, _partnerName, partnerInitials, partnerGradient),
            if (!hasConversation)
              const Expanded(
                child: SLEmptyState(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Conversation unavailable',
                  subtitle: "This conversation can't be opened from here yet.",
                ),
              )
            else ...[
              Expanded(
                child: chat.isLoading && items.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: SL.teal))
                    : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _item(context, items[i], isPro),
                          ],
                        ],
                      ),
              ),
              _inputBar(context, partnerFirst),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String name, String initials, Gradient gradient) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 12, 18, 14),
      child: Row(
        children: [
          const SLBackButton(),
          const SizedBox(width: 11),
          SLAvatar(initials, gradient: gradient, size: 40, fontSize: 13),
          const SizedBox(width: 11),
          Expanded(
            child: Text(name, style: SL.manrope(14.5, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, ChatItem item, bool isPro) {
    final mine = item.fromClient != isPro;
    return switch (item.kind) {
      ChatItemKind.text => _Bubble(incoming: !mine, text: item.text, time: item.time),
      ChatItemKind.quote => _QuoteCard(
          item: item,
          mine: mine,
          onAccept: () => _accept(item),
          onDecline: () => _decline(item),
        ),
      ChatItemKind.image => _ImageBubble(incoming: !mine, url: item.imageUrl!),
    };
  }

  Future<void> _sendPhoto(BuildContext context) async {
    final bytes = await pickImageBytes(context);
    if (bytes == null || !context.mounted) return;
    try {
      await context.read<ChatController>().sendImage(bytes, 'photo.jpg');
      if (!context.mounted) return;
      _scrollToEnd();
    } catch (e) {
      if (!context.mounted) return;
      slSnack(context, 'Failed to send photo: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline);
    }
  }

  Widget _inputBar(BuildContext context, String partnerFirst) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.paddingOf(context).bottom + 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECF0F2))),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Send a quote or photo',
            child: GestureDetector(
              onTap: () => _openComposerMenu(context),
              child: const Icon(Icons.add_circle_outline_rounded, size: 23, color: SL.teal),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: SL.bg, borderRadius: BorderRadius.circular(99)),
              child: TextField(
                controller: _composer,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                cursorColor: SL.teal,
                style: SL.manrope(13.5, weight: FontWeight.w600, color: SL.ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Message $partnerFirst…',
                  hintStyle: SL.manrope(13.5, color: SL.hint),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _send,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded, size: 17, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openComposerMenu(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration:
                    BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
              ),
              const SizedBox(height: 14),
              _sheetAction(ctx, Icons.description_outlined, 'Send a quote',
                  'Propose a price for the job', () {
                Navigator.pop(ctx);
                _composeQuote(context);
              }),
              _sheetAction(ctx, Icons.photo_camera_outlined, 'Send a photo', 'From your gallery', () {
                Navigator.pop(ctx);
                _sendPhoto(context);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetAction(
      BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .09), borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, size: 18, color: SL.teal),
      ),
      title: Text(title, style: SL.manrope(13.5, weight: FontWeight.w800)),
      subtitle: Text(subtitle, style: SL.manrope(11.5, color: SL.hint)),
    );
  }

  Future<void> _composeQuote(BuildContext context) async {
    final description = TextEditingController();
    final price = TextEditingController();
    var includeDateTime = false;
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration:
                        BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Send a quote', style: SL.sora(17)),
                const SizedBox(height: 4),
                Text('They can accept it right from the chat.',
                    style: SL.manrope(12.5, color: SL.muted)),
                const SizedBox(height: 16),
                const SLFieldLabel('Price'),
                SLTextField(
                  controller: price,
                  hint: '95',
                  prefixText: r'$ ',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => Validators.amount(v, 'Price'),
                ),
                const SizedBox(height: 14),
                const SLFieldLabel('Description (optional)'),
                SLTextField(
                  controller: description,
                  hint: 'e.g. Kitchen sink leak repair',
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => setSheet(() => includeDateTime = !includeDateTime),
                  child: Row(
                    children: [
                      SLCheckbox(checked: includeDateTime),
                      const SizedBox(width: 10),
                      Text('Suggest a date & time (optional)',
                          style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.ink)),
                    ],
                  ),
                ),
                if (includeDateTime) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: selectedDate ?? now,
                              firstDate: now,
                              lastDate: now.add(const Duration(days: 90)),
                            );
                            if (picked != null) setSheet(() => selectedDate = picked);
                          },
                          child: _pickerField(
                            Icons.calendar_today_outlined,
                            selectedDate == null
                                ? 'Pick a date'
                                : '${selectedDate!.month}/${selectedDate!.day}/${selectedDate!.year}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            final picked =
                                await showTimePicker(context: ctx, initialTime: selectedTime ?? TimeOfDay.now());
                            if (picked != null) setSheet(() => selectedTime = picked);
                          },
                          child: _pickerField(
                            Icons.access_time_rounded,
                            selectedTime == null ? 'Pick a time' : selectedTime!.format(ctx),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                SLPrimaryButton('Send Quote', onTap: () async {
                  if (!formKey.currentState!.validate()) return;
                  final priceVal = double.tryParse(price.text.trim()) ?? 0;
                  String? proposedAtIso;
                  if (includeDateTime && selectedDate != null) {
                    final t = selectedTime ?? const TimeOfDay(hour: 10, minute: 0);
                    final combined = DateTime(
                        selectedDate!.year, selectedDate!.month, selectedDate!.day, t.hour, t.minute);
                    proposedAtIso = combined.toUtc().toIso8601String();
                  }
                  Navigator.pop(ctx);
                  try {
                    await context.read<ChatController>().sendQuote(
                          price: priceVal,
                          message: description.text.trim().isEmpty ? null : description.text.trim(),
                          proposedAtIso: proposedAtIso,
                        );
                    if (!context.mounted) return;
                    slSnack(context, 'Quote sent');
                    _scrollToEnd();
                  } catch (e) {
                    if (!context.mounted) return;
                    slSnack(context,
                        'Failed to send quote: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
                        icon: Icons.error_outline);
                  }
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pickerField(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SL.bgSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SL.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: SL.teal),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: SL.manrope(12.5, weight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.incoming, required this.text, required this.time});
  final bool incoming;
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: incoming ? Colors.white : SL.teal,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(incoming ? 5 : 16),
            bottomRight: Radius.circular(incoming ? 16 : 5),
          ),
          boxShadow: incoming
              ? const [
                  BoxShadow(color: Color(0x1F082C34), blurRadius: 8, offset: Offset(0, 2), spreadRadius: -3),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: incoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(text, style: SL.manrope(13, color: incoming ? SL.ink : Colors.white, height: 1.5)),
            const SizedBox(height: 4),
            Text(time,
                style: SL.manrope(10, color: incoming ? SL.hint : Colors.white.withValues(alpha: .7))),
          ],
        ),
      ),
    );
  }
}

/// Renders a [ChatItem] of kind image as a photo bubble, fetched from the
/// backend by URL (Cloudinary) rather than held as raw bytes.
class _ImageBubble extends StatelessWidget {
  const _ImageBubble({required this.incoming, required this.url});
  final bool incoming;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(incoming ? 5 : 16),
          bottomRight: Radius.circular(incoming ? 16 : 5),
        ),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .6),
          decoration: BoxDecoration(boxShadow: SL.cardShadowLg),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: SL.teal))),
            errorBuilder: (context, error, stack) =>
                const SizedBox(height: 120, child: Center(child: Icon(Icons.broken_image_outlined, color: SL.hint))),
          ),
        ),
      ),
    );
  }
}

/// Renders a [ChatItem] of kind quote as a card: the recipient can accept or
/// decline it (accepting hands off to booking-confirm); the sender sees a
/// pending state; a declined/superseded quote shows a closed state instead.
class _QuoteCard extends StatelessWidget {
  const _QuoteCard(
      {required this.item, required this.mine, required this.onAccept, required this.onDecline});
  final ChatItem item;
  final bool mine;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
          boxShadow: SL.cardShadowLg,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: SL.teal.withValues(alpha: .07),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined, size: 15, color: SL.tealDeep),
                  const SizedBox(width: 8),
                  Text('Custom Quote',
                      style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
                  const Spacer(),
                  if (item.accepted) const Icon(Icons.check_circle_rounded, size: 16, color: SL.green),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.price, style: SL.sora(20, weight: FontWeight.w800, color: SL.teal)),
                  if (item.title.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(item.title, style: SL.manrope(13, color: SL.body, height: 1.4)),
                  ],
                  if (item.date.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.event_outlined, size: 13, color: SL.muted),
                        const SizedBox(width: 5),
                        Text(item.date, style: SL.manrope(12, color: SL.muted)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 11),
                  _actionRow(
                    accepted: item.accepted,
                    closed: item.closed,
                    mine: mine,
                    onAccept: onAccept,
                    onDecline: onDecline,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared action row for a quote card: accepted, declined/superseded
/// ("closed"), my-own pending state, or (for the recipient) Accept + Decline.
Widget _actionRow({
  required bool accepted,
  required bool closed,
  required bool mine,
  required VoidCallback onAccept,
  required VoidCallback onDecline,
}) {
  if (accepted) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration:
          BoxDecoration(color: SL.green.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
      child: Text('✓ Accepted', style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.green)),
    );
  }
  if (closed) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(10)),
      child: Text('No longer active', style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.hint)),
    );
  }
  if (mine) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(10)),
      child: Text('Sent — awaiting response', style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.hint)),
    );
  }
  return Row(
    children: [
      Expanded(
        child: GestureDetector(
          onTap: onAccept,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(10)),
            child: Text('✓ Accept Quote', style: SL.manrope(12.5, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: onDecline,
        child: Container(
          width: 38,
          height: 38,
          decoration:
              BoxDecoration(border: Border.all(color: SL.border), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.close_rounded, size: 16, color: SL.hint),
        ),
      ),
    ],
  );
}
```

- [ ] **Step 4: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues (this was the last file with stale references to the old `ChatItem`/`ChatController` API).

Run: `cd mobile && flutter test test/screens/client/chat_screen_test.dart`
Expected: PASS (all 3 tests).

Run the full suite once to confirm nothing elsewhere regressed: `cd mobile && flutter test`
Expected: same pass count as before this plan started, plus this plan's new/changed tests, all passing.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/client/chat_screen.dart mobile/test/screens/client/chat_screen_test.dart
git commit -m "feat: rewrite ChatScreen onto the real chat/quote API with a unified quote composer"
```

---

## Task 5: Update every chat navigation call site

**Files:**
- Modify: `mobile/lib/screens/client/booking_confirmed_screen.dart`
- Modify: `mobile/lib/screens/client/booking_detail_screen.dart`
- Modify: `mobile/lib/screens/worker/incoming_request_screen.dart`
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart`
- Modify: `mobile/lib/screens/worker/worker_jobs_screen.dart`
- Modify: `mobile/lib/screens/worker/worker_job_detail_screen.dart`
- Modify: `mobile/lib/screens/client/my_bookings_screen.dart`
- Modify: `mobile/lib/screens/client/pro_profile_screen.dart`
- (`job_offers_screen.dart`'s call site is handled in Task 6, not here — it's part of a larger handler rewrite)
- (`messages_screen.dart` is explicitly NOT touched — see Global Constraints)

**Interfaces:**
- Consumes: `Routes.chat` with the new `{otherUserId, partnerName, partnerTrade?}` argument shape from Task 4. `Booking.clientId` from Task 1.
- Produces: nothing new — this task is purely call-site updates, no new public API.

- [ ] **Step 1: `booking_confirmed_screen.dart`**

At line 144-145, change:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': pro.name})),
```

to:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade})),
```

- [ ] **Step 2: `booking_detail_screen.dart`**

At lines 87-90, change:

```dart
              onTap: () => Navigator.pushNamed(
                context,
                Routes.chat,
                arguments: {'partner': pro.name},
              ),
```

to:

```dart
              onTap: () => Navigator.pushNamed(
                context,
                Routes.chat,
                arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade},
              ),
```

- [ ] **Step 3: `incoming_request_screen.dart`** (worker messaging the client — needs `Booking.clientId` from Task 1)

At lines 247-248, change:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': b.clientName}),
```

to:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': b.clientId, 'partnerName': b.clientName}),
```

- [ ] **Step 4: `services_pricing_screen.dart`** (worker messaging the client)

At lines 850-851, change:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': booking.clientName}),
```

to:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': booking.clientId, 'partnerName': booking.clientName}),
```

- [ ] **Step 5: `worker_jobs_screen.dart`** (two call sites, both worker messaging the client, both currently passing a bare `String` argument that `ChatScreen` silently ignored — genuinely fixing broken behavior, not just changing its shape)

At line 169-170, change:

```dart
                SlidableAction(
                  onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                      arguments: confirmed[i].clientName),
```

to:

```dart
                SlidableAction(
                  onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': confirmed[i].clientId, 'partnerName': confirmed[i].clientName}),
```

At line 397, change:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat, arguments: b.clientName),
```

to:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': b.clientId, 'partnerName': b.clientName}),
```

- [ ] **Step 6: `worker_job_detail_screen.dart`** (worker messaging the client)

At lines 93-94, change:

```dart
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'partner': clientName}),
```

to:

```dart
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'otherUserId': b?.clientId ?? '', 'partnerName': clientName}),
```

(`b` is the nullable `Booking?` already in scope in this file per the existing `final b = args is Booking ? args : null;` line — reuse it rather than introducing a new variable.)

- [ ] **Step 7: `my_bookings_screen.dart`** (three call sites, client messaging the pro)

At lines 334-335, change:

```dart
        SlidableAction(
            onPressed: (_) =>
                Navigator.pushNamed(context, Routes.chat, arguments: {'partner': b.pro.name}),
```

to:

```dart
        SlidableAction(
            onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade}),
```

At lines 513-515, change:

```dart
                child: _cardBtn('Message', filled: false,
                    onTap: () => Navigator.pushNamed(context, Routes.chat,
                        arguments: {'partner': b.pro.name})),
```

to:

```dart
                child: _cardBtn('Message', filled: false,
                    onTap: () => Navigator.pushNamed(context, Routes.chat,
                        arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade})),
```

At lines 534-536, change:

```dart
                child: _cardBtn('Message Pro', filled: false,
                    onTap: () => Navigator.pushNamed(context, Routes.chat,
                        arguments: {'partner': b.pro.name})),
```

to:

```dart
                child: _cardBtn('Message Pro', filled: false,
                    onTap: () => Navigator.pushNamed(context, Routes.chat,
                        arguments: {'otherUserId': b.pro.id, 'partnerName': b.pro.name, 'partnerTrade': b.pro.trade})),
```

- [ ] **Step 8: `pro_profile_screen.dart`** (client messaging the pro)

At line 326, change:

```dart
          onTap: () => Navigator.pushNamed(context, Routes.chat, arguments: {'partner': pro.name}),
```

to:

```dart
          onTap: () => Navigator.pushNamed(context, Routes.chat,
              arguments: {'otherUserId': pro.id, 'partnerName': pro.name, 'partnerTrade': pro.trade}),
```

- [ ] **Step 9: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 4 — none of these are logic changes, just argument-map literals, so no test should need updating. If any test asserts on the OLD `{'partner': ...}` shape at one of these call sites specifically (as opposed to the two `chat_screen_test.dart` tests already rewritten in Task 4), investigate and fix it as part of this task.

- [ ] **Step 10: Commit**

```bash
git add mobile/lib/screens/client/booking_confirmed_screen.dart mobile/lib/screens/client/booking_detail_screen.dart mobile/lib/screens/worker/incoming_request_screen.dart mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/worker/worker_jobs_screen.dart mobile/lib/screens/worker/worker_job_detail_screen.dart mobile/lib/screens/client/my_bookings_screen.dart mobile/lib/screens/client/pro_profile_screen.dart
git commit -m "fix: pass real otherUserId to every chat navigation call site, fix 2 silently-broken ones"
```

---

## Task 6: Fix `job_offers_screen.dart`'s accept handler

**Files:**
- Modify: `mobile/lib/screens/client/job_offers_screen.dart`

**Interfaces:**
- Consumes: `JobController.acceptOffer` (unchanged, existing signature), `Routes.chat` with the new argument shape from Task 4/5.
- Produces: nothing new — this is a behavior fix to match the backend's Task 5 change (`acceptOffer` creates a `Quote`, not a `Booking`, so this screen can no longer pretend a booking already exists right after accepting).

- [ ] **Step 1: Replace the `_accept` handler**

In `mobile/lib/screens/client/job_offers_screen.dart`, replace the entire `_accept` method (currently lines 35-102) with:

```dart
  Future<void> _accept(BuildContext context, JobOffer offer) async {
    if (_acceptingOfferId != null) return;
    setState(() => _acceptingOfferId = offer.id);

    final jobController = context.read<JobController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final job = jobController.current;

    if (offer.id.isEmpty || job == null || job.id.isEmpty) {
      setState(() => _acceptingOfferId = null);
      messenger.showSnackBar(const SnackBar(content: Text('This offer is missing required data.')));
      return;
    }

    try {
      await jobController.acceptOffer(offer.id, jobPostId: job.id);
      if (!mounted) return;
      // Accepting an offer creates a Quote in the conversation with this
      // worker (see backend acceptOffer) — the client reviews and accepts
      // that quote from chat, same mechanism as any other quote, which is
      // what turns it into a real Booking.
      navigator.pushNamed(Routes.chat, arguments: {
        'otherUserId': offer.workerId,
        'partnerName': offer.name,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _acceptingOfferId = null);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to accept offer: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}')),
      );
    }
  }
```

This drops the `bookingController` parameter entirely, the fake `Booking`/`Pro` reconstruction, the `bookingController.select(...)`/`loadBookings()`/`firstWhere` matching heuristic, and the fallback `startFor`/`update`/`confirm()` mock-booking path (that fallback existed for the case of missing real ids, which the new early-return above now handles explicitly with a clear error instead of silently faking a booking).

Also update the existing "Chat" button in `_OfferCard` (lines 317-319) to match the new argument shape, for consistency (it already had the correct `offer.workerId` available, just needs the shape updated):

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': offer.name}),
```

to:

```dart
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': offer.workerId, 'partnerName': offer.name}),
```

- [ ] **Step 2: Check for now-unused imports**

`MockData` and `Booking`/`Pro`/`BookingStatus` may no longer be referenced in this file after removing the fake-booking construction — run `flutter analyze` (next step) and remove any import it flags as unused. Don't remove an import speculatively; only remove what analyze actually flags.

- [ ] **Step 3: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 5. If a widget test for `job_offers_screen.dart` exists and asserts on the old post-accept navigation target (`Routes.bookingConfirmed`), update it to assert `Routes.chat` instead — check `mobile/test/screens/client/` for a matching file first.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/screens/client/job_offers_screen.dart
git commit -m "fix: accepting a job offer opens the conversation instead of faking an immediate booking"
```

---

## Post-plan note

This closes the mobile half of the core negotiation flow. Still explicitly deferred, per the agreed 5-phase roadmap: the messages inbox list (`messages_screen.dart`, Phase 2), rating/review display reading a mock helper instead of live data (Phase 2), UI-consistency polish like the raw `TextField` in the composer (Phase 4), and gigId-tagging for chat-negotiated gig quotes (no entry point currently threads a gigId into the composer — a natural follow-up once a gig detail page grows a "Negotiate price" action, not required for the core flow to work correctly).
