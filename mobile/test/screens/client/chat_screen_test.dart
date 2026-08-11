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
  testWidgets('ChatScreen opened with otherUserId and partnerName shows that name in the header',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {
      'otherUserId': 'worker-42',
      'partnerName': 'Sarah Chen',
    }));
    await tester.pump();

    expect(find.text('Sarah Chen'), findsOneWidget);
  });

  testWidgets('ChatScreen opened without otherUserId shows the conversation-unavailable state, not a crash',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {'partner': 'Legacy Name'}));
    await tester.pump();

    expect(find.text('Conversation unavailable'), findsOneWidget);
  });

  testWidgets('ChatScreen opened with no arguments at all shows the conversation-unavailable state',
      (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump();

    expect(find.text('Conversation unavailable'), findsOneWidget);
  });
}
