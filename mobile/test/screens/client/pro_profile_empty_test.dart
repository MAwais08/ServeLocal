import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/pro_profile_screen.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/widgets/common.dart';

/// With no worker selected (`CatalogController.viewing == null`) the profile
/// screen must show an honest empty state — never fall back to a hardcoded
/// "Marcus" placeholder persona the way the old MockData-backed screen did.
void main() {
  testWidgets('ProProfileScreen with nothing in view shows an empty state, not a placeholder pro',
      (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CatalogController>(create: (_) => CatalogController()),
        ],
        child: const MaterialApp(home: ProProfileScreen()),
      ),
    );
    await tester.pump();

    expect(find.byType(SLEmptyState), findsOneWidget);
    expect(find.textContaining('Marcus'), findsNothing);
  });
}
