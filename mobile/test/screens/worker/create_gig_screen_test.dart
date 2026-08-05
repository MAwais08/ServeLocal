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
// fixture photo without throwing during the widget test (avoids polluting
// the test run with an unrelated "invalid image data" exception).
final Uint8List _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakeCatalogService extends CatalogService {
  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async =>
      [{'name': 'Plumbing', 'id': 'cat-plumbing-1'}];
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
  });

  testWidgets('saving edits to an existing gig calls the real GigService instead of mock data', (tester) async {
    // The screen's content exceeds the default 800x600 test surface, and the
    // sliver-backed ListView only inflates elements near the viewport — so
    // the Save button never enters the element tree without a taller surface.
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

    await tester.tap(find.text('Save Gig Changes'));
    await tester.pumpAndSettle();

    expect(fakeGigService.updateGigCalled, isTrue);
    expect(fakeGigService.receivedPhotoUrls, ['https://cdn.test/gig-photo.jpg']);
  });
}


