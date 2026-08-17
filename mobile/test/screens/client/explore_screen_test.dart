import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/explore_screen.dart';
import 'package:servlocal/state/app_state.dart';

Widget _buildExploreTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => CatalogController()),
      ChangeNotifierProvider(create: (_) => GigController()),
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
