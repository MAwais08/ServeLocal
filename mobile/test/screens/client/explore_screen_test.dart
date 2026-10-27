import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/client/explore_screen.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/services/gig_service.dart';
import 'package:servlocal/state/app_state.dart';

/// Two active gigs so the results list, its "N service gigs" label, and the
/// favourite hearts on each card have something to render without a backend
/// (ExploreScreen no longer falls back to MockData.mockGigs).
class _SeededGigService extends GigService {
  @override
  Future<List<ServiceGig>> fetchGigs({String? categoryId, String? query}) async => [
        ServiceGig(
          id: 'g1',
          title: 'Emergency leak repair',
          category: 'Plumbing',
          price: r'$95',
          description: 'Fast P-trap and under-sink pipe fixes.',
          workerName: 'Jane Doe',
          workerAvatar: 'JD',
          workerId: 'w1',
        ),
        ServiceGig(
          id: 'g2',
          title: 'Water heater flush',
          category: 'Plumbing',
          price: r'$120',
          description: 'Annual sediment flush and safety check.',
          workerName: 'Bob Smith',
          workerAvatar: 'BS',
          workerId: 'w2',
        ),
      ];

  @override
  Future<List<ServiceGig>> getMyGigs() async => const [];
}

/// No-op favourites so the optimistic toggle in the gig-card heart sticks
/// (a real CatalogService would hit the network and revert).
class _NoopCatalogService extends CatalogService {
  @override
  Future<void> addFavourite(String workerId) async {}

  @override
  Future<void> removeFavourite(String workerId) async {}

  @override
  Future<List<Pro>> fetchFavourites() async => const [];

  @override
  Future<List<Pro>> searchWorkers({String? query}) async => const [];

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async => const [];

  @override
  Future<List<Map<String, dynamic>>> fetchGroupedCategories() async => const [];
}

Widget _buildExploreTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider(create: (_) => AddressController()),
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => CatalogController(catalog: _NoopCatalogService())),
      ChangeNotifierProvider(
        create: (_) => GigController(
          gigService: _SeededGigService(),
          catalogService: _NoopCatalogService(),
        ),
      ),
    ],
    child: const MaterialApp(
      home: ExploreScreen(),
    ),
  );
}

void main() {
  testWidgets('ExploreScreen tune icon opens Filter Professionals bottom sheet', (tester) async {
    await tester.pumpWidget(_buildExploreTestWidget());
    await tester.pumpAndSettle();

    // Verify initial service gig count label is displayed
    expect(find.textContaining('service gig'), findsOneWidget);

    // Tap tune filter icon button
    final tuneIcon = find.byIcon(Icons.tune_rounded);
    expect(tuneIcon, findsOneWidget);
    await tester.tap(tuneIcon);
    await tester.pumpAndSettle();

    // Verify filter bottom sheet opens with title and filter sections
    expect(find.text('Filter Professionals'), findsOneWidget);
    expect(find.text('Service Category'), findsOneWidget);
    expect(find.text('Distance Radius'), findsOneWidget);
    expect(find.text('Price range'), findsOneWidget);
    expect(find.text('Availability'), findsOneWidget);

    // Tap '<5 mi' distance chip to activate a filter
    await tester.tap(find.text('<5 mi'));
    await tester.pumpAndSettle();

    // Verify active badge in top right appears
    expect(find.text('1 Active'), findsOneWidget);

    // Tap Apply/Show Filters button
    final applyBtn = find.textContaining('Show');
    expect(applyBtn, findsOneWidget);
    await tester.tap(applyBtn);
    await tester.pumpAndSettle();

    // Verify bottom sheet closes and list is updated
    expect(find.text('Filter Professionals'), findsNothing);
  });

  testWidgets('tapping a gig card favorite heart toggles CatalogController', (tester) async {
    // The gig list exceeds the default 800x600 test surface, and the
    // sliver-backed ListView only inflates elements near the viewport — so
    // the not-yet-favourited gig cards (further down the mock list) never
    // enter the element tree without a taller surface.
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_buildExploreTestWidget());
    await tester.pumpAndSettle();

    final heart = find.byIcon(Icons.favorite_border_rounded);
    expect(heart, findsWidgets);

    await tester.tap(heart.first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
  });
}
