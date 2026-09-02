import 'api_client.dart';

/// Worker-account operations that aren't part of auth. Verification document
/// uploads mirror [GigService.uploadPhoto]: post the bytes as multipart, unwrap
/// the one field we need, and let failures propagate as [ApiException] rather
/// than swallowing them.
class WorkerService {
  final ApiClient _api;

  WorkerService({ApiClient? api}) : _api = api ?? ApiClient();

  /// Uploads the government ID. The backend sets `verificationStatus: PENDING`
  /// and echoes it back — that string is what the caller adopts.
  Future<String> uploadGovId(List<int> bytes, String filename) async {
    final res = await _api.postMultipart('/workers/me/id', 'idDoc', bytes, filename);
    if (res is Map<String, dynamic> && res['verificationStatus'] is String) {
      return res['verificationStatus'] as String;
    }
    throw ApiException(statusCode: 500, message: 'Failed to upload government ID');
  }

  /// Uploads the proof-of-insurance document. Same contract as [uploadGovId].
  Future<String> uploadInsurance(List<int> bytes, String filename) async {
    final res = await _api.postMultipart('/workers/me/insurance', 'insuranceDoc', bytes, filename);
    if (res is Map<String, dynamic> && res['verificationStatus'] is String) {
      return res['verificationStatus'] as String;
    }
    throw ApiException(statusCode: 500, message: 'Failed to upload insurance document');
  }
}
