import '../models/models.dart';
import 'api_client.dart';

/// Reads the worker's real earnings ledger (`/api/workers/me/earnings`) —
/// derived server-side from completed, cash-confirmed `Booking` rows, not a
/// separately persisted transaction table (ServLocal never touches job
/// payments, so there is nothing else to record).
class EarningsService {
  final ApiClient _api;

  EarningsService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<EarningsSummary> getEarnings() async {
    final res = await _api.get('/workers/me/earnings');
    if (res is Map<String, dynamic>) return EarningsSummary.fromJson(res);
    throw ApiException(statusCode: 500, message: 'Failed to load earnings');
  }
}
