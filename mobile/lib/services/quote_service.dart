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
