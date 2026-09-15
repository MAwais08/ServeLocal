import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/services_pricing_screen.dart';
import 'package:servlocal/services/gig_service.dart';
import 'package:servlocal/state/app_state.dart';

/// Real GigController() -> GigService() -> ApiClient hits the network; in a
/// Flutter widget test the fake HttpClient always returns 400 (see
/// flutter_test's own warning about this), so GigService.getMyGigs() always
/// throws, GigController.hasLoadedMyGigs never flips true, and
/// _buildListedGigsTab's loading-skeleton branch (SLSkeletonCard, whose
/// shimmer AnimationController runs forever via ..repeat()) never unmounts —
/// pumpAndSettle then times out regardless of what _buildWorkerGigCard
/// renders. Faking just GigService (same pattern as
/// create_gig_screen_test.dart's _RecordingGigService) lets the fetch
/// resolve immediately with one gig so the screen reaches its loaded state.
/// BookingService is left real/default per the brief: BookingService.
/// fetchBookings() catches each of its underlying calls individually, so it
/// always resolves (with an empty list here) instead of throwing.
class _FakeGigService extends GigService {
  @override
  Future<List<ServiceGig>> getMyGigs() async => [
        ServiceGig(
          id: 'gig-1',
          title: 'Emergency Pipe Leak Repair',
          category: 'Plumbing',
          price: r'$95',
          description: 'Fixing leaks fast and cleanly.',
          workerName: 'Marcus Johnson',
          workerAvatar: 'MJ',
        ),
      ];
}

Widget _buildTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => GigController(gigService: _FakeGigService())),
      ChangeNotifierProvider(create: (_) => ReviewController()),
    ],
    child: const MaterialApp(home: ServicesPricingScreen()),
  );
}

void main() {
  testWidgets('My Gigs list renders storefront gig card and header', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('My Gigs'), findsWidgets);
    expect(find.text('Create New Gig'), findsOneWidget);
    expect(find.text('Emergency Pipe Leak Repair'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);
  });
}
