import 'api_client.dart';

/// Reads and writes for the client→worker `Review` table. Instance class over
/// an optional [ApiClient], like every other service. Failures propagate as
/// [ApiException] so a caller can tell "request failed" from "no reviews".
class ReviewService {
  final ApiClient _api;

  ReviewService({ApiClient? api}) : _api = api ?? ApiClient();

  /// `GET /api/workers/:workerId/reviews/summary` → `{ avgRating, total, distribution }`.
  Future<Map<String, dynamic>> getWorkerReviewSummary(String workerId) async {
    final res = await _api.get('/workers/$workerId/reviews/summary');
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to load review summary');
  }

  /// `GET /api/workers/:workerId/reviews` → the `reviews` array (raw JSON maps).
  Future<List<Map<String, dynamic>>> getWorkerReviews(String workerId) async {
    final res = await _api.get('/workers/$workerId/reviews');
    if (res is Map<String, dynamic> && res['reviews'] is List) {
      return (res['reviews'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// `GET /api/clients/:clientId/reviews/summary` → `{ avgRating, total, distribution }`.
  /// The reviews a client has received from workers after completed jobs.
  Future<Map<String, dynamic>> getClientReviewSummary(String clientId) async {
    final res = await _api.get('/clients/$clientId/reviews/summary');
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to load review summary');
  }

  /// `GET /api/clients/:clientId/reviews` → the `reviews` array (raw JSON maps),
  /// each keyed under `worker` (not `author`) for who left the review.
  Future<List<Map<String, dynamic>>> getClientReviews(String clientId) async {
    final res = await _api.get('/clients/$clientId/reviews');
    if (res is Map<String, dynamic> && res['reviews'] is List) {
      return (res['reviews'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// `POST /api/bookings/:bookingId/review`.
  Future<Map<String, dynamic>?> submitReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    final res = await _api.post('/bookings/$bookingId/review', {
      'rating': rating,
      'tags': tags,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
    return res is Map<String, dynamic> ? res : null;
  }
}
