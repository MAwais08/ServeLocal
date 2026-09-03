import '../models/models.dart';
import 'api_client.dart';

/// Worker search, worker profile, categories and favourites. No local cache and
/// no fixtures — every method hits the API.
class CatalogService {
  final ApiClient _api;

  CatalogService({ApiClient? api}) : _api = api ?? ApiClient();

  /// `GET /api/workers/search` (optionally `?q=`) → the visible worker list.
  Future<List<Pro>> searchWorkers({String? query}) async {
    final q = query?.trim() ?? '';
    final path = q.isEmpty ? '/workers/search' : '/workers/search?q=${Uri.encodeComponent(q)}';
    final res = await _api.get(path);
    if (res is Map<String, dynamic> && res['workers'] is List) {
      return (res['workers'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Pro.fromJson)
          .toList();
    }
    return const [];
  }

  Future<Pro?> fetchProProfile(String userId) async {
    final res = await _api.get('/workers/profile/$userId');
    if (res is Map<String, dynamic>) {
      return Pro.fromJson(res);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final res = await _api.get('/categories');
    final List<Map<String, dynamic>> results = [];
    if (res is Map<String, dynamic> && res['groups'] is List) {
      for (final group in res['groups'] as List) {
        if (group is Map<String, dynamic> && group['categories'] is List) {
          for (final cat in group['categories'] as List) {
            if (cat is Map<String, dynamic>) {
              results.add(cat);
            }
          }
        }
      }
    } else if (res is List) {
      results.addAll(res.cast<Map<String, dynamic>>());
    }
    return results;
  }

  /// Group-preserving variant of [fetchCategories] — returns the raw `groups`
  /// array (`[{ group, categories: [{id, name, icon, activeWorkerCount}] }]`)
  /// so the categories screen can render one section per server group, in
  /// server order. [fetchCategories] stays flat for `GigController`.
  Future<List<Map<String, dynamic>>> fetchGroupedCategories() async {
    final res = await _api.get('/categories');
    if (res is Map<String, dynamic> && res['groups'] is List) {
      return (res['groups'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// `GET /api/favourites` → the client's favourited workers, resolved to full
  /// [Pro]s. A favourite whose profile is no longer visible (lapsed
  /// subscription / suspended) is dropped from the list.
  Future<List<Pro>> fetchFavourites() async {
    final res = await _api.get('/favourites');
    if (res is Map<String, dynamic> && res['favourites'] is List) {
      final workerIds = (res['favourites'] as List)
          .whereType<Map<String, dynamic>>()
          .map((f) => f['workerId'] as String?)
          .whereType<String>()
          .toList();
      final pros = await Future.wait(workerIds.map((id) => fetchProProfile(id).catchError((_) => null)));
      return pros.whereType<Pro>().toList();
    }
    return const [];
  }

  Future<void> addFavourite(String workerId) async {
    await _api.post('/favourites', {'workerId': workerId});
  }

  Future<void> removeFavourite(String workerId) async {
    await _api.delete('/favourites/$workerId');
  }
}
