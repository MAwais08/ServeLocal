import 'api_client.dart';

/// Reads and writes for the client's real saved-address book
/// (`/api/addresses`). Failures propagate as [ApiException] so a caller can
/// tell "request failed" from "no addresses".
class AddressService {
  final ApiClient _api;

  AddressService({ApiClient? api}) : _api = api ?? ApiClient();

  /// `GET /api/addresses` → the `addresses` array (raw JSON maps), default first.
  Future<List<Map<String, dynamic>>> getAddresses() async {
    final res = await _api.get('/addresses');
    if (res is Map<String, dynamic> && res['addresses'] is List) {
      return (res['addresses'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// `POST /api/addresses`. The first address a client ever saves always
  /// becomes the default server-side, regardless of [isDefault].
  Future<Map<String, dynamic>> createAddress({
    required String kind,
    required String label,
    required String line,
    bool isDefault = false,
  }) async {
    final res = await _api.post('/addresses', {
      'kind': kind,
      'label': label,
      'line': line,
      if (isDefault) 'isDefault': true,
    });
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to save address');
  }

  /// `PATCH /api/addresses/:id`.
  Future<Map<String, dynamic>> updateAddress(
    String id, {
    required String kind,
    required String label,
    required String line,
  }) async {
    final res = await _api.patch('/addresses/$id', {'kind': kind, 'label': label, 'line': line});
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to update address');
  }

  /// `DELETE /api/addresses/:id`.
  Future<void> deleteAddress(String id) async {
    await _api.delete('/addresses/$id');
  }

  /// `POST /api/addresses/:id/default`.
  Future<Map<String, dynamic>> setDefaultAddress(String id) async {
    final res = await _api.post('/addresses/$id/default', const {});
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to set default address');
  }
}
