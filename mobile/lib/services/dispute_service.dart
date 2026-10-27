import 'api_client.dart';

/// Reports a problem with a booking (`POST /disputes`). Failures propagate as [ApiException].
class DisputeService {
  DisputeService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<void> report({
    required String bookingId,
    required String issueType,
    required String description,
  }) =>
      _api.post('/disputes', {
        'bookingId': bookingId,
        'issueType': issueType,
        'description': description,
      });
}
