import '../models/models.dart';
import 'api_client.dart';

class BookingService {
  final ApiClient _api;

  BookingService({ApiClient? api}) : _api = api ?? ApiClient();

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

  Future<List<Booking>> fetchBookings() async {
    final results = await Future.wait([
      _api.get('/bookings/mine').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/mine?status=past').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/mine?status=all').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/worker/mine').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/worker/mine?status=pending').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/worker/mine?status=completed').catchError((_) => <String, dynamic>{}),
      _api.get('/bookings/worker/mine?status=all').catchError((_) => <String, dynamic>{}),
    ]);
    final List<Booking> all = [];
    final Set<String> seenIds = {};

    for (final res in results) {
      if (res is Map<String, dynamic> && res['bookings'] is List) {
        for (final item in (res['bookings'] as List)) {
          if (item is Map<String, dynamic>) {
            final b = Booking.fromJson(item);
            final key = b.id.isNotEmpty ? b.id : '${b.ref}_${b.service}';
            if (!seenIds.contains(key)) {
              seenIds.add(key);
              all.add(b);
            }
          }
        }
      }
    }
    return all;
  }

  Future<Booking> acceptBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/accept', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> declineBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/decline', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> completeBooking(String bookingId, double finalAmount) async {
    final res = await _api.post('/bookings/$bookingId/complete', {
      'finalAmount': finalAmount,
      'cashConfirmed': true,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> cancelBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/cancel', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> proposeReschedule(String bookingId, String proposedAtIso) async {
    final res = await _api.post('/bookings/$bookingId/reschedule', {
      'proposedAt': proposedAtIso,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> acceptReschedule(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/accept-reschedule', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> declineReschedule(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/decline-reschedule', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> submitReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    final res = await _api.post('/bookings/$bookingId/review', {
      'rating': rating,
      'tags': tags,
      if (comment != null && comment.isNotEmpty) 'comment': comment,
    });
    return res as Map<String, dynamic>;
  }

  /// Worker rates the client — hits the separate /worker-review endpoint
  /// which uses the WorkerReview table (correct FK: workerId→Worker, clientId→Client).
  Future<Map<String, dynamic>> submitWorkerReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    final res = await _api.post('/bookings/$bookingId/worker-review', {
      'rating': rating,
      'tags': tags,
      if (comment != null && comment.isNotEmpty) 'comment': comment,
    });
    return res as Map<String, dynamic>;
  }
}