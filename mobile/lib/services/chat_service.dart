import '../models/models.dart';
import 'api_client.dart';

String formatMessageTime(String? isoString) {
  if (isoString == null || isoString.isEmpty) return 'Just now';
  try {
    final dt = DateTime.parse(isoString).toLocal();
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $period';
  } catch (_) {
    return 'Just now';
  }
}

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
    int page = 1,
  }) async {
    final res = await _api.get('/conversations/$conversationId/messages${page > 1 ? '?page=$page' : ''}');
    if (res is Map<String, dynamic> && res['messages'] is List) {
      final list = res['messages'] as List;
      return list
          .map((item) => _toChatItem(item as Map<String, dynamic>, currentUserId: currentUserId, isPro: isPro))
          .toList();
    }
    return [];
  }

  ChatItem _toChatItem(Map<String, dynamic> map, {required String currentUserId, required bool isPro}) {
    final item = _buildChatItem(map, currentUserId: currentUserId, isPro: isPro);
    final created = map['createdAt'];
    if (created is String) item.sentAt = DateTime.tryParse(created)?.toLocal();
    return item;
  }

  ChatItem _buildChatItem(Map<String, dynamic> map, {required String currentUserId, required bool isPro}) {
    final senderId = map['senderId'] as String? ?? '';
    final fromClient = senderId == currentUserId ? !isPro : isPro;
    final createdAt = map['createdAt'] as String? ?? '';
    final timeStr = formatMessageTime(createdAt);

    final quote = map['quote'] as Map<String, dynamic>?;
    if (quote != null) {
      final priceNum = double.tryParse(quote['price'].toString()) ?? 0;
      // ONE parse of quote.proposedAt feeds both the raw DateTime (used to set
      // BookingDraft.selectedDateTime when the quote is accepted) and the
      // human-readable label rendered on the quote card.
      final proposedAt = _parseProposedAt(quote['proposedAt'] as String?);
      final bookingObj = quote['booking'];
      final hasBooking = quote['hasBooking'] == true ||
          bookingObj != null ||
          quote['bookingId'] != null;
      final bookingStatus = quote['bookingStatus'] as String? ??
          (bookingObj is Map ? bookingObj['status']?.toString() : null);

      final jobPost = quote['jobPost'] as Map<String, dynamic>?;
      return ChatItem(
        kind: ChatItemKind.quote,
        jobTitle: jobPost?['title'] as String?,
        jobDescription: jobPost?['description'] as String?,
        fromClient: fromClient,
        time: timeStr,
        title: quote['message'] as String? ?? '',
        price: '\$${priceNum.toStringAsFixed(0)}',
        date: proposedAt == null ? '' : _formatProposedAt(proposedAt),
        proposedAt: proposedAt,
        refId: quote['id'] as String? ?? '',
        quoteStatus: quote['status'] as String?,
        accepted: quote['status'] == 'ACCEPTED',
        hasBooking: hasBooking,
        bookingStatus: bookingStatus,
      );
    }

    // A job offer is shown as a card carrying its price, estimate, message and current status.
    final offer = map['jobOffer'] as Map<String, dynamic>?;
    if (offer != null) {
      final price = double.tryParse(offer['price'].toString()) ?? 0;
      final minutes = (offer['estimatedMinutes'] as num?)?.toInt();
      final status = offer['status'] as String?;
      return ChatItem(
        kind: ChatItemKind.offer,
        fromClient: fromClient,
        time: timeStr,
        title: offer['message'] as String? ?? '',
        price: '\$${price.toStringAsFixed(0)}',
        text: minutes == null ? '' : '$minutes min',
        refId: offer['id'] as String? ?? '',
        quoteStatus: status,
        accepted: status == 'ACCEPTED',
      );
    }

    final imageUrl = map['imageUrl'] as String?;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ChatItem.image(fromClient: fromClient, time: timeStr, imageUrl: imageUrl);
    }

    final content = map['content'] as String? ?? '';
    if (content.isEmpty) {
      // The job-marketplace flow creates messages carrying only a jobOfferId or
      // an appointmentRequestId and no content — without a placeholder they
      // render as an empty bubble (a client landing in a conversation right
      // after accepting a job offer sees exactly such a message). A full card
      // UI for these two types is deliberately out of scope; this is a stopgap.
      if (map['jobOfferId'] != null) {
        return ChatItem.text(fromClient: fromClient, time: timeStr, text: 'Sent an offer');
      }
      if (map['appointmentRequestId'] != null) {
        return ChatItem.text(fromClient: fromClient, time: timeStr, text: 'Proposed an appointment');
      }
    }
    return ChatItem.text(fromClient: fromClient, time: timeStr, text: content);
  }

  /// Parses the backend's ISO-8601 `quote.proposedAt` into a local [DateTime],
  /// returning null when it is absent, empty, or unparseable.
  static DateTime? _parseProposedAt(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return DateTime.parse(raw).toLocal();
    } catch (_) {
      return null;
    }
  }

  static String _formatProposedAt(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.month}/${dt.day}/${dt.year} at $hour:$minute $period';
  }

  /// Marks the other person's messages in this conversation as read
  /// (`POST /conversations/:id/read`); this is what clears their unread badge.
  Future<void> markRead(String conversationId) async {
    await _api.post('/conversations/$conversationId/read', {});
  }

  Future<void> sendMessage(String conversationId, String content) async {
    await _api.post('/conversations/$conversationId/messages', {'content': content});
  }

  Future<void> sendImage(String conversationId, List<int> bytes, String filename) async {
    await _api.postMultipart('/conversations/$conversationId/messages/image', 'file', bytes, filename);
  }
}

bool sameChatDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today", "Yesterday", or "Mon 9 Nov" (with the year once it is not this year), for a chat's day separators.
String chatDayLabel(DateTime when, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final d = DateTime(when.year, when.month, when.day);
  final t = DateTime(today.year, today.month, today.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final base = '${days[when.weekday - 1]} ${when.day} ${months[when.month - 1]}';
  return when.year == today.year ? base : '$base ${when.year}';
}
