import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/catalog_service.dart';

/// Path-aware fake: some tests here (fetchFavourites) need two different
/// responses for two different calls in one method, so this keys canned
/// responses by path rather than returning one static mockResponse like the
/// simpler FakeApiClient pattern in booking_service_test.dart.
class FakeApiClient extends ApiClient {
  final Map<String, dynamic> responses;
  final Set<String> pathsThatThrow;
  final List<String> pathsCalled = [];
  Map<String, dynamic>? lastPostBody;
  String? lastPostPath;

  FakeApiClient(this.responses, {this.pathsThatThrow = const {}});

  @override
  Future<dynamic> get(String path) async {
    pathsCalled.add(path);
    if (pathsThatThrow.contains(path)) {
      throw Exception('API error: $path');
    }
    return responses[path];
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    lastPostPath = path;
    lastPostBody = body;
    return responses[path];
  }

  @override
  Future<dynamic> delete(String path, {Map<String, dynamic>? body}) async {
    pathsCalled.add(path);
    return responses[path];
  }
}

void main() {
  group('searchWorkers', () {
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

      final result = await service.searchWorkers(query: 'plumb');

      expect(api.pathsCalled, contains('/workers/search?q=plumb'));
      expect(result.length, 1);
      expect(result.first.name, 'Jane Doe');
      expect(result.first.rating, '4.5');
    });

    test('hits the unqualified path and returns an empty list when there is no workers array', () async {
      final api = FakeApiClient({'/workers/search': <String, dynamic>{}});
      final service = CatalogService(api: api);

      final result = await service.searchWorkers();

      expect(api.pathsCalled, contains('/workers/search'));
      expect(result, isEmpty);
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

    test('drops a favourite if fetchProProfile fails, but returns the successful ones', () async {
      final api = FakeApiClient({
        '/favourites': {
          'favourites': [
            {'id': 'f1', 'clientId': 'c1', 'workerId': 'w1', 'createdAt': '2026-01-01T00:00:00.000Z'},
            {'id': 'f2', 'clientId': 'c1', 'workerId': 'w2', 'createdAt': '2026-01-02T00:00:00.000Z'},
            {'id': 'f3', 'clientId': 'c1', 'workerId': 'w3', 'createdAt': '2026-01-03T00:00:00.000Z'},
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
        '/workers/profile/w3': {
          'id': 'w3',
          'trade': 'Electrician',
          'user': {'fullName': 'Bob Smith'},
          'avgRating': 4.8,
          'reviewCount': 25,
          'visitFee': 90,
          'bio': 'Licensed electrician',
        },
      }, pathsThatThrow: {'/workers/profile/w2'});
      final service = CatalogService(api: api);

      final result = await service.fetchFavourites();

      // Should return 2 (successful) instead of failing with 3, dropping the failed w2
      expect(result.length, 2);
      expect(result.map((p) => p.id), containsAll(['w1', 'w3']));
      expect(result.map((p) => p.id), isNot(contains('w2')));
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
