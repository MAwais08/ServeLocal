import '../data/mock_data.dart';
import 'api_client.dart';

class CatalogService {
  final ApiClient _api;
  final List<Pro> _cachedPros = [];

  CatalogService({ApiClient? api}) : _api = api ?? ApiClient() {
    _cachedPros.addAll(MockData.pros);
  }

  List<Pro> allPros() => List.unmodifiable(_cachedPros);

  List<Pro> searchPros([String? query]) {
    final q = query?.trim().toLowerCase() ?? '';
    if (q.isEmpty) return List.unmodifiable(_cachedPros);
    return _cachedPros
        .where((p) => p.name.toLowerCase().contains(q) || p.trade.toLowerCase().contains(q))
        .toList();
  }

  Future<List<Pro>> fetchProsFromApi({String? query}) async {
    final path = (query != null && query.isNotEmpty)
        ? '/workers/search?q=${Uri.encodeComponent(query)}'
        : '/workers/search';
    final res = await _api.get(path);
    if (res is Map<String, dynamic> && res['workers'] is List) {
      final list = (res['workers'] as List)
          .map((e) => Pro.fromJson(e as Map<String, dynamic>))
          .toList();
      if (list.isNotEmpty) {
        _cachedPros.clear();
        _cachedPros.addAll(list);
      }
      return list.isNotEmpty ? list : List.unmodifiable(_cachedPros);
    }
    return List.unmodifiable(_cachedPros);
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
    return [];
  }

  Future<void> addFavourite(String workerId) async {
    await _api.post('/favourites', {'workerId': workerId});
  }

  Future<void> removeFavourite(String workerId) async {
    await _api.delete('/favourites/$workerId');
  }
}
