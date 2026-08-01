import '../models/models.dart';
import 'api_client.dart';

class GigService {
  final ApiClient _api;

  GigService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<List<ServiceGig>> getMyGigs() async {
    final res = await _api.get('/gigs/me');
    if (res is List) {
      return res.map((e) => ServiceGig.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<List<ServiceGig>> fetchGigs({String? categoryId, String? query}) async {
    final queryParams = <String>[];
    if (categoryId != null && categoryId.isNotEmpty) {
      queryParams.add('categoryId=${Uri.encodeComponent(categoryId)}');
    }
    if (query != null && query.trim().isNotEmpty) {
      queryParams.add('query=${Uri.encodeComponent(query.trim())}');
    }

    final path = queryParams.isEmpty ? '/gigs' : '/gigs?${queryParams.join('&')}';
    final res = await _api.get(path);

    if (res is Map<String, dynamic> && res['gigs'] is List) {
      final list = res['gigs'] as List;
      return list.map((e) => ServiceGig.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<ServiceGig> createGig({
    required String categoryId,
    required String title,
    required String description,
    required double price,
    String priceType = 'FIXED',
    int? estimatedDurationMinutes,
    String? turnaround,
    List<String>? whatsIncluded,
    List<String>? photoUrls,
  }) async {
    final res = await _api.post('/gigs', {
      'categoryId': categoryId,
      'title': title,
      'description': description,
      'price': price,
      'priceType': priceType,
      if (estimatedDurationMinutes != null) 'estimatedDurationMinutes': estimatedDurationMinutes,
      if (turnaround != null) 'turnaround': turnaround,
      if (whatsIncluded != null && whatsIncluded.isNotEmpty) 'whatsIncluded': whatsIncluded,
      if (photoUrls != null && photoUrls.isNotEmpty) 'photoUrls': photoUrls,
    });
    return ServiceGig.fromJson(res as Map<String, dynamic>);
  }

  Future<ServiceGig> updateGig(String id, Map<String, dynamic> data) async {
    final res = await _api.patch('/gigs/$id', data);
    return ServiceGig.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteGig(String id) async {
    await _api.delete('/gigs/$id');
  }

  Future<String> uploadPhoto(List<int> bytes, String filename) async {
    final res = await _api.postMultipart('/gigs/photos', 'file', bytes, filename);
    if (res is Map<String, dynamic> && res['photoUrl'] is String) {
      return res['photoUrl'] as String;
    }
    throw ApiException(statusCode: 500, message: 'Failed to upload gig photo');
  }
}
