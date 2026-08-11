import '../models/models.dart';
import 'api_client.dart';

class ChatService {
  final ApiClient _api;

  ChatService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<List<Map<String, dynamic>>> getConversations() async {
    final res = await _api.get('/conversations');
    if (res is List) {
      return res.cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<List<ChatItem>> getMessages(String conversationId, {required bool isClient}) async {
    final res = await _api.get('/conversations/$conversationId/messages');
    if (res is Map<String, dynamic> && res['messages'] is List) {
      final list = res['messages'] as List;
      return list.map((item) {
        final map = item as Map<String, dynamic>;
        final content = map['content'] as String? ?? '';
        final imageUrl = map['imageUrl'] as String?;
        final createdAt = map['createdAt'] as String? ?? '';
        final timeStr = createdAt.length >= 16 ? createdAt.substring(11, 16) : 'Just now';
        if (imageUrl != null && imageUrl.isNotEmpty) {
          return ChatItem.image(fromClient: isClient, time: timeStr, imageUrl: imageUrl);
        }
        return ChatItem.text(fromClient: isClient, time: timeStr, text: content);
      }).toList();
    }
    return [];
  }

  Future<void> sendMessage(String conversationId, String content) async {
    await _api.post('/conversations/$conversationId/messages', {'content': content});
  }
}
