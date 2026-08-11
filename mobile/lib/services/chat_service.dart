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
