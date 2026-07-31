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
    String? photoUrl,
  }) async {
    final res = await _api.post('/bookings', {
      'workerId': workerId,
      'scheduledAt': scheduledAt,
      'address': address,
      'description': description,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<List<Booking>> fetchBookings() async {
    final results = await Future.wait([
      _api.get('/bookings/mine'),
      _api.get('/bookings/mine?status=past'),
    ]);
    final List<Booking> all = [];
    for (final res in results) {
      if (res is Map<String, dynamic> && res['bookings'] is List) {
        all.addAll((res['bookings'] as List).map((e) => Booking.fromJson(e as Map<String, dynamic>)));
      }
    }
    return all;
  }

  Future<Booking> cancelBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/cancel', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<Booking> submit(BookingDraft draft, String ref) async {
    try {
      return await createBooking(
        workerId: draft.pro?.id.isNotEmpty == true ? draft.pro!.id : draft.pro?.name ?? '',
        scheduledAt: DateTime.now().toIso8601String(),
        address: draft.address,
        description: draft.serviceLabel,
      );
    } catch (_) {
      // Fallback for offline / dummy mode testing per AGENTS.md rule #1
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
      );
    }
  }
}
