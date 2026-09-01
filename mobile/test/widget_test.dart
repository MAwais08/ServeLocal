import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:servlocal/main.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/routes.dart';
import 'package:servlocal/screens/client/messages_screen.dart';
import 'package:servlocal/services/chat_service.dart';
import 'package:servlocal/state/app_state.dart';

/// Serves a fixed conversation list to [ChatController.loadInbox], so the
/// messages inbox renders without the real GET /api/conversations call —
/// same injection style as `_SeededChatService` in chat_screen_test.dart.
class _InboxChatService extends ChatService {
  _InboxChatService(this.conversations);
  final List<Map<String, dynamic>> conversations;

  @override
  Future<List<Map<String, dynamic>>> getConversations() async => conversations;
}

final _seededInbox = <Map<String, dynamic>>[
  {
    'id': 'c-marcus',
    'otherParticipant': {
      'id': 'w-marcus',
      'fullName': 'Marcus Johnson',
      'avatarUrl': null,
      'trade': 'Master Plumber',
    },
    'lastMessage': {
      'content': "Perfect — here's a booking confirmation:",
      'imageUrl': null,
      'senderId': 'w-marcus',
      'createdAt': '2026-09-01T10:12:00.000Z',
    },
    'unreadCount': 2,
  },
  {
    'id': 'c-elena',
    'otherParticipant': {
      'id': 'w-elena',
      'fullName': 'Elena Rodriguez',
      'avatarUrl': null,
      'trade': 'Licensed Electrician',
    },
    'lastMessage': null,
    'unreadCount': 0,
  },
];

Widget _messagesHarness(ChatController chat, {ValueChanged<Object?>? onChatRoute}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()..setRole(UserRole.client)),
      ChangeNotifierProvider<ChatController>.value(value: chat),
    ],
    child: MaterialApp(
      home: const MessagesScreen(),
      onGenerateRoute: (settings) {
        if (settings.name == Routes.chat) onChatRoute?.call(settings.arguments);
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SizedBox.shrink(),
        );
      },
    ),
  );
}

void main() {
  // A phone-tall surface so lazy ListViews build their full content.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ServLocalApp());
    await tester.pumpAndSettle();
  }

  Future<void> openSignIn(WidgetTester tester) async {
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
  }

  testWidgets('App boots to the splash screen with one CTA', (WidgetTester tester) async {
    await pumpApp(tester);
    expect(find.text('ServLocal'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Sign In role toggle swaps client/pro copy', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    expect(find.text('Sign in to book local pros'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);

    await tester.tap(find.text("I'm a pro"));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to manage your jobs & earnings'), findsOneWidget);
    expect(find.text('Become a pro'), findsOneWidget);
  });

  testWidgets('Empty Sign In surfaces validation errors', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    // Still on the sign-in screen.
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Invalid email is rejected', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  Future<void> signInAsClient(WidgetTester tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(Scaffold).first);
    final session = Provider.of<SessionState>(context, listen: false);
    session.adopt(const AppUser(name: 'Jenna Torres', email: 'jenna.torres@example.com', role: UserRole.client));
    Navigator.pushNamedAndRemoveUntil(context, Routes.home, (route) => false);
    await tester.pumpAndSettle();
  }

  Future<void> signInAsPro(WidgetTester tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(Scaffold).first);
    final session = Provider.of<SessionState>(context, listen: false);
    session.adopt(const AppUser(name: 'Marcus Johnson', email: 'marcus@example.com', role: UserRole.pro));
    Navigator.pushNamedAndRemoveUntil(context, Routes.workerDashboard, (route) => false);
    await tester.pumpAndSettle();
  }

  testWidgets('App boots to the splash screen with one CTA', (WidgetTester tester) async {
    await pumpApp(tester);
    expect(find.text('ServLocal'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Sign In role toggle swaps client/pro copy', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    expect(find.text('Sign in to book local pros'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);

    await tester.tap(find.text("I'm a pro"));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to manage your jobs & earnings'), findsOneWidget);
    expect(find.text('Become a pro'), findsOneWidget);
  });

  testWidgets('Empty Sign In surfaces validation errors', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    // Still on the sign-in screen.
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Invalid email is rejected', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Valid Sign In lands on Home with a derived greeting', (WidgetTester tester) async {
    await signInAsClient(tester);
    expect(find.textContaining('Hi Jenna'), findsOneWidget);
  });

  testWidgets('Create Account validates required fields', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Name is required'), findsOneWidget);
  });

  testWidgets('Messages search filters threads live', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final chat = ChatController(chatService: _InboxChatService(_seededInbox));
    await tester.pumpWidget(_messagesHarness(chat));
    await tester.pumpAndSettle();

    expect(find.text('Marcus Johnson'), findsOneWidget);
    expect(find.text('Elena Rodriguez'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Search conversations'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Elena');
    await tester.pumpAndSettle();

    expect(find.text('Marcus Johnson'), findsNothing);
    expect(find.text('Elena Rodriguez'), findsOneWidget);
  });

  testWidgets('Tapping a thread opens the chat route with its otherUserId',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Object? chatArgs;
    final chat = ChatController(chatService: _InboxChatService(_seededInbox));
    await tester.pumpWidget(_messagesHarness(chat, onChatRoute: (a) => chatArgs = a));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Marcus Johnson'));
    await tester.pumpAndSettle();

    expect(chatArgs, isA<Map>());
    expect((chatArgs! as Map)['otherUserId'], 'w-marcus');
  });

  testWidgets('Bookings tab hides Back via the tab bar but shows it when pushed',
      (WidgetTester tester) async {
    await signInAsClient(tester);

    // Reached via the bottom-nav tab (a replace, nothing to pop) — no Back button,
    // and the nav bar itself must still be there to escape the screen.
    await tester.tap(find.byIcon(Icons.calendar_month_rounded).last);
    await tester.pumpAndSettle();

    expect(find.text("Everything you've booked or posted, in one place"), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);

    // Reached via a real push (Account → Past Orders) — Back should work.
    await tester.tap(find.byIcon(Icons.person_outline_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Past Orders'));
    await tester.pumpAndSettle();

    expect(find.text("Everything you've booked or posted, in one place"), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
  });

  testWidgets('Google sign-in signs you in and lands on Home', (WidgetTester tester) async {
    await pumpApp(tester);
    await openSignIn(tester);

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hi Sam'), findsOneWidget);
  });

  testWidgets('Settings Language picker persists the choice', (WidgetTester tester) async {
    await signInAsClient(tester);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();

    expect(find.text('Español'), findsOneWidget);
  });

  testWidgets('Verification submits and auto-approves after review', (WidgetTester tester) async {
    await signInAsPro(tester);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verification Status'));
    await tester.pumpAndSettle();

    expect(find.text('Not started'), findsOneWidget);

    // Picking a real document needs the OS file dialog, which the test
    // harness can't drive — supply the bytes directly and exercise the
    // real submit → pending → verified state machine instead.
    final verification =
        Provider.of<VerificationController>(tester.element(find.byType(Scaffold).first), listen: false);
    verification.setIdDoc(Uint8List.fromList([1, 2, 3]));
    verification.setInsuranceDoc(Uint8List.fromList([4, 5, 6]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Submit for Review'));
    await tester.pump();
    expect(find.text('Pending review'), findsWidgets);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Verified'), findsWidgets);
  });

  testWidgets('Blocking a date shows it in the blocked list and can be removed',
      (WidgetTester tester) async {
    await signInAsPro(tester);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Calendar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('＋ Block a Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fri, May 29'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Fri, May 29'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Fri, May 29'), findsNothing);
  });

  testWidgets('Updating the payment method reflects on the subscription screen',
      (WidgetTester tester) async {
    await signInAsPro(tester);

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscription'));
    await tester.pumpAndSettle();

    expect(find.textContaining('4242'), findsOneWidget);

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Marcus Johnson');
    await tester.enterText(find.byType(TextFormField).at(1), '4111111111111234');
    await tester.enterText(find.byType(TextFormField).at(2), '12 / 28');
    await tester.enterText(find.byType(TextFormField).at(3), '123');
    await tester.tap(find.text('Save Card'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1234'), findsOneWidget);
  });
}
