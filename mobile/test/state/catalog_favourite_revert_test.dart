import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

/// A network failure on `addFavourite` must not leave the UI showing a
/// favourite the server never recorded: `toggleFavourite` adds optimistically,
/// then reverts on failure, reports the raw message (no `Exception:` prefix),
/// and returns the reverted state.
class _FailingCatalogService extends CatalogService {
  @override
  Future<void> addFavourite(String workerId) async {
    throw Exception('network down');
  }

  @override
  Future<List<Pro>> fetchFavourites() async => const [];
}

Pro _pro() => Pro(
      id: 'w1',
      name: 'Jane Doe',
      initials: 'JD',
      gradient: SL.avatarTeal,
      trade: 'Plumber',
      rating: '0.0',
      reviews: '0 reviews',
      distance: '2.5 mi',
      response: '< 15 min',
      price: r'$75',
      bio: 'Licensed & verified local pro.',
    );

void main() {
  test('toggleFavourite reverts the optimistic add when the API call fails', () async {
    final controller = CatalogController(catalog: _FailingCatalogService());
    final pro = _pro();

    final result = await controller.toggleFavourite(pro);

    expect(result, isFalse);
    expect(controller.favouritesError, 'network down');
    expect(controller.favourites, isNot(contains(pro)));
    expect(controller.isFavourite(pro), isFalse);
  });
}
