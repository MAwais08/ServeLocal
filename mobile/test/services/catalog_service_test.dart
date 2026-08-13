import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/catalog_service.dart';

/// Path-aware fake: some tests here (fetchFavourites) need two different
/// responses for two different calls in one method, so this keys canned
/// responses by path rather than returning one static mockResponse like the
/// simpler FakeApiClient pattern in booking_service_test.dart.
class FakeApiClient extends ApiClient {
  final Map<String, dynamic> responses;
  final List<String> pathsCalled = [];
  Map<String, dynamic>? lastPostBody;
  String? lastPostPath;

  FakeApiClient(this.responses);

  @override
  Future<dynamic> get(String path) async {
    pathsCalled.add(path);
    return responses[path];
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    lastPostPath = path;
    lastPostBody = body;
    return responses[path];
  }

  @override
  Future<dynamic> delete(String path) async {
    pathsCalled.add(path);
    return responses[path];
  }
}

void main() {
  group('fetchProsFromApi', () {
    test('unwraps the {workers: [...]} response and uses the q query param', () async {
      final api = FakeApiClient({
        '/workers/search?q=plumb': {
          'workers': [
            {
              'id': 'w1',
              'trade': 'Plumber',
              'user': {'fullName': 'Jane Doe'},
              'avgRating': 4.5,
              'reviewCount': 12,
              'visitFee': 80,
              'bio': 'Licensed plumber',
            },
          ],
          'page': 1,
          'limit': 20,
        },
      });
      final service = CatalogService(api: api);

      final result = await service.fetchProsFromApi(query: 'plumb');

      expect(result.length, 1);
      expect(result.first.name, 'Jane Doe');
      expect(result.first.rating, '4.5');
    });

    test('falls back to the cached list when the response has no workers array', () async {
      final api = FakeApiClient({'/workers/search': <String, dynamic>{}});
      final service = CatalogService(api: api);
      final before = service.allPros();

      final result = await service.fetchProsFromApi();

      expect(result, before);
    });
  });

  group('fetchFavourites', () {
    test('resolves each favourite workerId into a full Pro via fetchProProfile', () async {
      final api = FakeApiClient({
        '/favourites': {
          'favourites': [
            {'id': 'f1', 'clientId': 'c1', 'workerId': 'w1', 'createdAt': '2026-01-01T00:00:00.000Z'},
          ],
        },
        '/workers/profile/w1': {
          'id': 'w1',
          'trade': 'Plumber',
          'user': {'fullName': 'Jane Doe'},
          'avgRating': 4.5,
          'reviewCount': 12,
          'visitFee': 80,
          'bio': 'Licensed plumber',
        },
      });
      final service = CatalogService(api: api);

      final result = await service.fetchFavourites();

      expect(result.length, 1);
      expect(result.first.id, 'w1');
      expect(result.first.name, 'Jane Doe');
    });

    test('returns an empty list when the response has no favourites array', () async {
      final api = FakeApiClient({'/favourites': <String, dynamic>{}});
      final service = CatalogService(api: api);

      final result = await service.fetchFavourites();

      expect(result, isEmpty);
    });
  });

  group('addFavourite', () {
    test('posts to /favourites with workerId in the body', () async {
      final api = FakeApiClient({'/favourites': <String, dynamic>{}});
      final service = CatalogService(api: api);

      await service.addFavourite('w1');

      expect(api.lastPostPath, '/favourites');
      expect(api.lastPostBody, {'workerId': 'w1'});
    });
  });
}
