import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/chat_screen.dart';
import 'package:servlocal/state/app_state.dart';

Widget _buildTestWidget({Object? arguments}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider(create: (_) => ChatController()),
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => AddressController()),
    ],
    child: MaterialApp(
      onGenerateRoute: (settings) => MaterialPageRoute(
        settings: RouteSettings(arguments: arguments),
        builder: (_) => const ChatScreen(),
      ),
    ),
  );
}

void main() {
  testWidgets('ChatScreen opened with a partner argument shows that partner name', (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {'partner': 'Sarah Chen'}));
    await tester.pumpAndSettle();

    expect(find.text('Sarah Chen'), findsOneWidget);
  });

  testWidgets('ChatScreen opened with no argument falls back to the default partner', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('Marcus Johnson'), findsOneWidget);
  });
}
