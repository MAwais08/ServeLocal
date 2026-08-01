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
    expect(find.text('Max Visit Fee'), findsOneWidget);
    expect(find.text('Minimum Rating'), findsOneWidget);
    expect(find.text('Response Time'), findsOneWidget);

    // Tap '<$60' max price chip
    await tester.tap(find.text('<\$60'));
    await tester.pumpAndSettle();

    // Tap Apply/Show Filters button
    final applyBtn = find.textContaining('Show');
    expect(applyBtn, findsOneWidget);
    await tester.tap(applyBtn);
    await tester.pumpAndSettle();

    // Verify bottom sheet closes and list is updated
    expect(find.text('Filter Professionals'), findsNothing);
  });
}
