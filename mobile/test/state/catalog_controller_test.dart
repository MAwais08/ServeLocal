import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

Pro _pro(String id, String name) => Pro(
      id: id,
      name: name,
      initials: 'JD',
      gradient: SL.avatarTeal,
      trade: 'Plumber',
      rating: '4.5',
      reviews: '12 reviews',
      distance: '2.5 mi',
      response: '< 15 min',
      price: r'$80',
      bio: 'Licensed plumber',
    );

class FakeCatalogService extends CatalogService {
  List<Pro> favouritesToReturn = [];
  String? lastAddedId;
  String? lastRemovedId;
  bool throwOnAdd = false;
  bool throwOnRemove = false;

  @override
  Future<List<Pro>> fetchFavourites() async => favouritesToReturn;

  @override
  Future<void> addFavourite(String workerId) async {
    lastAddedId = workerId;
    if (throwOnAdd) throw Exception('Failed to add favourite');
  }

  @override
  Future<void> removeFavourite(String workerId) async {
    lastRemovedId = workerId;
    if (throwOnRemove) throw Exception('Failed to remove favourite');
  }
}

void main() {
  test('loadFavourites populates favourites from the service', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);

    await catalog.loadFavourites();

    expect(catalog.favouritesCount, 1);
    expect(catalog.favourites.first.name, 'Jane Doe');
    expect(catalog.isLoadingFavourites, isFalse);
  });

  test('isFavourite checks by Pro.id, not name', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    expect(catalog.isFavourite(_pro('w1', 'A different display name')), isTrue);
    expect(catalog.isFavourite(_pro('w2', 'Jane Doe')), isFalse);
  });

  test('toggleFavourite on a non-favourite adds it optimistically and calls addFavourite', () async {
    final service = FakeCatalogService();
    final catalog = CatalogController(service: service);

    final result = await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(result, isTrue);
    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isTrue);
    expect(service.lastAddedId, 'w1');
  });

  test('toggleFavourite on a favourite removes it optimistically and calls removeFavourite', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    final result = await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(result, isFalse);
    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isFalse);
    expect(service.lastRemovedId, 'w1');
  });

  test('toggleFavourite reverts the optimistic add if addFavourite fails', () async {
    final service = FakeCatalogService()..throwOnAdd = true;
    final catalog = CatalogController(service: service);

    await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isFalse);
    expect(catalog.errorMessage, isNotNull);
  });

  test('toggleFavourite reverts the optimistic remove if removeFavourite fails', () async {
    final service = FakeCatalogService()
      ..favouritesToReturn = [_pro('w1', 'Jane Doe')]
      ..throwOnRemove = true;
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isTrue);
    expect(catalog.errorMessage, isNotNull);
  });
}
