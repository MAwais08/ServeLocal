import 'api_client.dart';

class ReviewService {
  static final ApiClient _api = ApiClient();

  static Future<Map<String, dynamic>?> submitReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    try {
      final res = await _api.post('/bookings/$bookingId/review', {
        'rating': rating,
        'tags': tags,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      });
      return res as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getWorkerReviews(String workerId) async {
    try {
      final res = await _api.get('/workers/$workerId/reviews') as Map<String, dynamic>;
      return (res['reviews'] as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
