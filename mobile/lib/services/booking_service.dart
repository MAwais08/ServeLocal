import '../data/mock_data.dart';
import '../models/models.dart';
import 'api_client.dart';

class BookingService {
  final ApiClient _api;

  BookingService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Booking> submit(BookingDraft draft, String ref) async {
    try {
      final res = await _api.post('/bookings', {
        'workerId': draft.pro?.name ?? '',
        'service': draft.serviceLabel,
        'dateLabel': draft.dateLabel,
        'timeLabel': draft.timeLabel,
        'address': draft.address,
        'total': draft.total,
        'description': draft.description,
      });

      if (res is Map<String, dynamic> && res.containsKey('booking')) {
        return Booking.fromJson(res['booking'] as Map<String, dynamic>);
      }
    } catch (_) {
      // Fallback for offline / dummy mode testing per AGENTS.md rule #1
    }

    return Booking(
      ref: ref,
      pro: draft.pro ?? MockData.marcus,
      service: draft.serviceLabel,
      dateLabel: draft.dateLabel,
      timeLabel: draft.timeLabel,
      address: draft.address,
      total: draft.total,
      status: BookingStatus.pending,
      description: draft.description,
    );
  }

  Future<List<Booking>> fetchBookings() async {
    try {
      final res = await _api.get('/bookings');
      if (res is List) {
        return res.map((e) => Booking.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {
      // Fallback for offline / dummy mode
    }
    return [];
  }

  Future<void> cancelBooking(String bookingId) async {
    try {
      await _api.post('/bookings/$bookingId/cancel', {});
    } catch (_) {
      // Offline fallback
    }
  }
}
