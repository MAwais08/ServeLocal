import '../models/models.dart';
import 'api_client.dart';

class BookingService {
  final ApiClient _api;

  BookingService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Booking> submit(BookingDraft draft, String ref) async {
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
    throw ApiException(statusCode: 500, message: 'Failed to create booking');
  }

  Future<List<Booking>> fetchBookings() async {
    final res = await _api.get('/bookings');
    if (res is List) {
      return res.map((e) => Booking.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<void> cancelBooking(String bookingId) async {
    await _api.post('/bookings/$bookingId/cancel', {});
  }
}
