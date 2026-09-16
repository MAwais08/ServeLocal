import '../models/models.dart';
import 'api_client.dart';

/// Reads and writes for the worker's real calendar
/// (`/api/workers/me/blocked-dates`, `/api/workers/me/vacation-mode`,
/// `/api/workers/me/working-hours`).
/// Dates are always ISO 'YYYY-MM-DD' strings, both sent and received.
class CalendarService {
  final ApiClient _api;

  CalendarService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<List<String>> getBlockedDates() async {
    final res = await _api.get('/workers/me/blocked-dates');
    if (res is Map<String, dynamic> && res['dates'] is List) {
      return (res['dates'] as List).whereType<String>().toList();
    }
    return const [];
  }

  Future<void> addBlockedDate(String isoDate) async {
    await _api.post('/workers/me/blocked-dates', {'date': isoDate});
  }

  Future<void> removeBlockedDate(String isoDate) async {
    await _api.delete('/workers/me/blocked-dates/$isoDate');
  }

  Future<bool> getVacationMode() async {
    final res = await _api.get('/workers/me/vacation-mode');
    return res is Map<String, dynamic> && res['vacationMode'] == true;
  }

  Future<bool> setVacationMode(bool enabled) async {
    final res = await _api.patch('/workers/me/vacation-mode', {'enabled': enabled});
    if (res is Map<String, dynamic>) return res['vacationMode'] as bool? ?? enabled;
    throw ApiException(statusCode: 500, message: 'Failed to update vacation mode');
  }

  Future<List<WorkingHoursDay>> getWorkingHours() async {
    final res = await _api.get('/workers/me/working-hours');
    if (res is Map<String, dynamic> && res['hours'] is List) {
      return (res['hours'] as List)
          .whereType<Map<String, dynamic>>()
          .map(WorkingHoursDay.fromJson)
          .toList();
    }
    return const [];
  }

  Future<List<WorkingHoursDay>> setWorkingHours(List<WorkingHoursDay> hours) async {
    final res = await _api
        .patch('/workers/me/working-hours', {'hours': hours.map((h) => h.toJson()).toList()});
    if (res is Map<String, dynamic> && res['hours'] is List) {
      return (res['hours'] as List)
          .whereType<Map<String, dynamic>>()
          .map(WorkingHoursDay.fromJson)
          .toList();
    }
    throw ApiException(statusCode: 500, message: 'Failed to update working hours');
  }
}
