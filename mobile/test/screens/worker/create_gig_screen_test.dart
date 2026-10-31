import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/create_gig_screen.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/services/gig_service.dart';
import 'package:servlocal/state/app_state.dart';

// Minimal valid 1x1 transparent PNG, used so Image.memory can decode the
// fixture photo without throwing during the widget test.
final Uint8List _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakeCatalogService extends CatalogService {
  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async =>
      [
        {'name': 'Plumbing', 'id': 'cat-plumbing-1'},
        {'name': 'Painting', 'id': 'cat-painting-1'},
      ];
}

class _RecordingGigService extends GigService {
  bool updateGigCalled = false;
  List<String>? receivedPhotoUrls;

  @override
  Future<String> uploadPhoto(List<int> bytes, String filename) async => 'https://cdn.test/gig-photo.jpg';

  @override
  Future<ServiceGig> updateGig(String id, Map<String, dynamic> data) async {
    updateGigCalled = true;
    receivedPhotoUrls = (data['photoUrls'] as List?)?.cast<String>();
    return ServiceGig(
      id: id,
      title: data['title'] as String? ?? 'Untitled',
      category: 'Plumbing',
      price: '\$${data['price']}',
      description: data['description'] as String? ?? '',
      workerName: 'Marcus Johnson',
      workerAvatar: 'MJ',
      photoUrls: (data['photoUrls'] as List?)?.cast<String>() ?? const [],
    );
  }
}

void main() {
  testWidgets('renders initial step title Step 1 of 4 and progress bar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Step 1 of 4 · Category & Title'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(find.text('Next Step →'), findsOneWidget);
  });

  testWidgets('navigates forward through wizard steps with Next button when fields are valid', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Title input
    await tester.enterText(find.byType(TextFormField).first, 'Emergency Pipe Leak & Burst Repair');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Verify Step 2
    expect(find.text('Step 2 of 4 · Pricing & Turnaround'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);

    // Step 2: Price input
    await tester.enterText(find.byType(TextFormField).first, '95');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Verify Step 3
    expect(find.text('Step 3 of 4 · Description & Checklist'), findsOneWidget);

    // Step 3: Description input
    await tester.enterText(find.byType(TextFormField).first, 'Fixing leaks fast and cleanly with 90-day workmanship guarantee.');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Verify Step 4
    expect(find.text('Step 4 of 4 · Photos & Portfolio'), findsOneWidget);
    expect(find.text('Publish Service Gig'), findsOneWidget);
  });

  testWidgets('navigates backward through wizard steps with Back button', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Enter title & move to Step 2
    await tester.enterText(find.byType(TextFormField).first, 'Emergency Pipe Leak & Burst Repair');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    expect(find.text('Step 2 of 4 · Pricing & Turnaround'), findsOneWidget);

    // Tap Back
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Step 1 of 4 · Category & Title'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
  });

  testWidgets('prevents navigation to next step when validation fails', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Leave title blank & attempt Next
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Should stay on Step 1 and show snackbar
    expect(find.text('Step 1 of 4 · Category & Title'), findsOneWidget);
    expect(find.text('Add a title so clients know what you offer'), findsWidgets);
  });

  testWidgets('saving edits to an existing gig calls the real GigService instead of mock data', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    final existingGig = ServiceGig(
      id: 'gig-existing-1',
      title: 'Emergency Pipe Leak & Burst Repair',
      category: 'Plumbing',
      price: r'$95',
      description: 'Fixing leaks fast and cleanly.',
      workerName: 'Marcus Johnson',
      workerAvatar: 'MJ',
      photos: [_validPngBytes],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: MaterialApp(
          onGenerateRoute: (settings) => MaterialPageRoute(
            builder: (_) => const CreateGigScreen(),
            settings: RouteSettings(arguments: existingGig),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Progress through steps to reach Step 4 (Save Gig Changes)
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Gig Changes'));
    await tester.pumpAndSettle();

    expect(fakeGigService.updateGigCalled, isTrue);
    expect(fakeGigService.receivedPhotoUrls, ['https://cdn.test/gig-photo.jpg']);
  });

  testWidgets('allows selecting category from 2-column visual cards grid including Painting', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Painting'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);

    await tester.tap(find.text('Painting'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('renders Live Marketplace Card Preview box on Step 4', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Title
    await tester.enterText(find.byType(TextFormField).first, 'Emergency Pipe Leak & Burst Repair');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Step 2: Price
    await tester.enterText(find.byType(TextFormField).first, '95');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Step 3: Description
    await tester.enterText(find.byType(TextFormField).first, 'Fixing leaks fast and cleanly with 90-day workmanship guarantee.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Step 4 verification
    expect(find.text('Live Marketplace Card Preview'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('0 views'), findsNothing);
    expect(find.text('Book Service'), findsOneWidget);
  });

  testWidgets('updates turnaround selection and dynamic guidance banner on Step 2', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeGigService = _RecordingGigService();
    final gigController = GigController(gigService: fakeGigService, catalogService: _FakeCatalogService());

    await tester.pumpWidget(
      ChangeNotifierProvider<GigController>.value(
        value: gigController,
        child: const MaterialApp(
          home: CreateGigScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Fill title and move to Step 2
    await tester.enterText(find.byType(TextFormField).first, 'Emergency Pipe Leak & Burst Repair');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next Step →'));
    await tester.pumpAndSettle();

    // Default turnaround is '< 2 hrs' -> Speed Badge Advantage banner
    expect(find.text('Speed Badge Advantage'), findsOneWidget);
    expect(find.text('Gigs with fast turnaround are highlighted with an active badge in client search results.'), findsOneWidget);

    // Tap 'Same Day' chip
    await tester.tap(find.text('Same Day'));
    await tester.pumpAndSettle();

    expect(find.text('Same Day Service'), findsOneWidget);
    expect(find.text('Same day delivery is ideal for urgent repair requests and standard diagnostic inspections.'), findsOneWidget);

    // Tap '3 - 5 Days' chip
    await tester.ensureVisible(find.text('3 - 5 Days'));
    await tester.tap(find.text('3 - 5 Days'));
    await tester.pumpAndSettle();

    expect(find.text('Project Turnaround'), findsOneWidget);
    expect(find.text('Multi-day turnaround gives you adequate time for custom labor, parts sourcing, and quality checks.'), findsOneWidget);
  });
}
