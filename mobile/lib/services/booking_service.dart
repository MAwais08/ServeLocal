import '../models/models.dart';
import 'api_client.dart';

/// Open slots for one day, as the worker's clock reads them ("HH:mm"), plus the
/// worker's zone and its UTC offset that day — enough to turn a slot into an
/// exact instant on a phone in any zone.
class WorkerAvailability {
  const WorkerAvailability({required this.slots, this.timeZone, this.utcOffsetMinutes});
  final List<String> slots;
  final String? timeZone;
  final int? utcOffsetMinutes;
}

class BookingService {
  final ApiClient _api;

  BookingService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Booking> createBooking({
    required String workerId,
    required String scheduledAt,
    required String address,
    required String description,
    double? finalAmount,
    String? gigId,
    String? issueType,
    String? accessNotes,
    String? timeZone,
    String? photoUrl,
    String? quoteId,
  }) async {
    final res = await _api.post('/bookings', {
      'workerId': workerId,
      'scheduledAt': scheduledAt,
      'address': address,
      'description': description,
      if (finalAmount != null) 'finalAmount': finalAmount,
      if (gigId != null && gigId.isNotEmpty) 'gigId': gigId,
      if (issueType != null && issueType.isNotEmpty) 'issueType': issueType,
      if (accessNotes != null && accessNotes.isNotEmpty) 'accessNotes': accessNotes,
      if (timeZone != null && timeZone.isNotEmpty) 'timeZone': timeZone,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
      if (quoteId != null && quoteId.isNotEmpty) 'quoteId': quoteId,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<String> uploadBookingPhoto(List<int> bytes, String filename) async {
    final res = await _api.postMultipart('/bookings/photos', 'file', bytes, filename);
    if (res is Map<String, dynamic> && res['photoUrl'] is String) {
      return res['photoUrl'] as String;
    }
    throw ApiException(statusCode: 500, message: 'Failed to upload booking photo');
  }

  Future<Booking> startBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/start', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<WorkerAvailability> getWorkerAvailability(String workerId, String dateYmd) async {
    final res = await _api.get('/workers/$workerId/availability?date=$dateYmd');
    if (res is Map<String, dynamic> && res['slots'] is List) {
      return WorkerAvailability(
        slots: (res['slots'] as List).map((s) => s.toString()).toList(),
        timeZone: res['timeZone'] as String?,
        utcOffsetMinutes: (res['utcOffsetMinutes'] as num?)?.toInt(),
      );
    }
    return const WorkerAvailability(slots: []);
  }

  /// One older page of the client's past bookings (page 1 is already in fetchBookings).
  /// Returns the bookings and whether more pages exist.
  Future<({List<Booking> bookings, bool hasMore})> fetchPastPage(int page) =>
      fetchPage('/bookings/mine?status=past', page);

  /// One page of any booking list endpoint ([path] may already carry a query string).
  Future<({List<Booking> bookings, bool hasMore})> fetchPage(String path, int page) async {
    final res = await _api.get('$path${path.contains('?') ? '&' : '?'}page=$page');
    final list = <Booking>[];
    if (res is Map<String, dynamic> && res['bookings'] is List) {
      for (final item in (res['bookings'] as List)) {
        if (item is Map<String, dynamic>) list.add(Booking.fromJson(item));
      }
    }
    return (bookings: list, hasMore: res is Map<String, dynamic> && res['hasMore'] == true);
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