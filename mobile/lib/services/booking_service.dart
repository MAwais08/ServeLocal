import '../data/mock_data.dart';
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

  Future<Booking> submit(BookingDraft draft, String ref, {String? clientName, String? clientInitials}) async {
    try {
      final created = await createBooking(
        workerId: draft.pro?.id.isNotEmpty == true ? draft.pro!.id : draft.pro?.name ?? '',
        scheduledAt: DateTime.now().toIso8601String(),
        address: draft.address,
        description: draft.serviceLabel,
        finalAmount: draft.total,
      );
      final finalPro = (draft.pro != null && draft.pro!.name.isNotEmpty && draft.pro!.name != 'Service Professional')
          ? draft.pro!
          : created.pro;
      final finalClientName = (clientName != null && clientName.isNotEmpty) ? clientName : created.clientName;
      final finalClientInitials = clientInitials ?? _initials(finalClientName);
      return Booking(
        id: created.id,
        ref: created.ref,
        pro: finalPro,
        service: created.service.isNotEmpty && created.service != 'Local Service' ? created.service : draft.serviceLabel,
        dateLabel: created.dateLabel,
        timeLabel: created.timeLabel,
        address: created.address,
        total: '\$${draft.total.toStringAsFixed(0)}',
        status: created.status,
        description: created.description.isNotEmpty ? created.description : draft.description,
        clientName: finalClientName,
        clientInitials: finalClientInitials,
      );
    } catch (_) {
      final name = (clientName != null && clientName.isNotEmpty) ? clientName : 'Client';
      final initials = (clientInitials != null && clientInitials.isNotEmpty) ? clientInitials : _initials(name);
      return Booking(
        ref: ref,
        pro: draft.pro ?? MockData.marcus,
        service: draft.serviceLabel,
        dateLabel: draft.dateLabel,
        timeLabel: draft.timeLabel,
        address: draft.address,
        total: '\$${draft.total.toStringAsFixed(0)}',
        status: BookingStatus.pending,
        description: draft.description,
        clientName: name,
        clientInitials: initials,
      );
    }
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'CL';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}