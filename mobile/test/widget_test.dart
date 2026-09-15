import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:servlocal/main.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/routes.dart';
import 'package:servlocal/screens/client/categories_screen.dart';
import 'package:servlocal/screens/client/messages_screen.dart';
import 'package:servlocal/screens/client/reviews_screen.dart';
import 'package:servlocal/screens/worker/subscription_screen.dart';
import 'package:servlocal/screens/worker/update_payment_screen.dart';
import 'package:servlocal/screens/worker/verification_screen.dart';
import 'package:servlocal/services/auth_service.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/services/chat_service.dart';
import 'package:servlocal/services/review_service.dart';
import 'package:servlocal/services/subscription_service.dart';
import 'package:servlocal/services/worker_service.dart';
import 'package:servlocal/state/app_state.dart';

/// Records upload calls and returns the status the real backend would set
/// (`PENDING`), or throws when [fail] is set — the shape of a server that
/// rejected the upload after the UI already collected the bytes.
class _StubWorkerService extends WorkerService {
  _StubWorkerService({this.fail = false});
  final bool fail;
  int govIdCalls = 0;
  int insuranceCalls = 0;

  @override
  Future<String> uploadGovId(List<int> bytes, String filename) async {
    govIdCalls++;
    if (fail) throw Exception('Upload rejected by server');
    return 'PENDING';
  }

  @override
  Future<String> uploadInsurance(List<int> bytes, String filename) async {
    insuranceCalls++;
    if (fail) throw Exception('Upload rejected by server');
    return 'PENDING';
  }
}

/// Never touches the network — [VerificationController.loadFromServer] becomes
/// a no-op, so a test controls the status entirely through [hydrate].
class _NoNetworkAuthService extends AuthService {
  @override
  Future<AppUser?> fetchCurrentUser() async => null;
}

Widget _verificationHarness(VerificationController v) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionState>(create: (_) => SessionState()..setRole(UserRole.pro)),
      ChangeNotifierProvider<VerificationController>.value(value: v),
    ],
    child: const MaterialApp(home: VerificationScreen()),
  );
}

/// Feeds fixed subscription state to [PaymentController] — no network. `cancel`
/// throws the backend's 409 when [cancelThrows] is set.
class _FakeSubscriptionService extends SubscriptionService {
  _FakeSubscriptionService({
    this.statusValue = 'ACTIVE',
    this.invoiceList = const [],
    this.cancelThrows = false,
  });
  final String statusValue;
  final List<Map<String, dynamic>> invoiceList;
  final bool cancelThrows;

  @override
  Future<Map<String, dynamic>> getMySubscription() async =>
      {'subscriptionStatus': statusValue, 'currentPeriodEnd': '2026-07-15T00:00:00.000Z'};

  @override
  Future<List<Map<String, dynamic>>> listInvoices({int page = 1, int limit = 20}) async =>
      invoiceList;

  @override
  Future<void> cancel() async {
    if (cancelThrows) throw Exception('No active subscription to cancel');
  }

  @override
  Future<Map<String, dynamic>> startMockTrial() async =>
      {'subscriptionStatus': 'TRIALING', 'currentPeriodEnd': '2026-08-30T00:00:00.000Z'};
}

Widget _subscriptionHarness(PaymentController p) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionState>(create: (_) => SessionState()..setRole(UserRole.pro)),
      ChangeNotifierProvider<PaymentController>.value(value: p),
      ChangeNotifierProvider<BookingController>(create: (_) => BookingController()),
    ],
    child: const MaterialApp(home: SubscriptionScreen()),
  );
}

/// Serves a fixed grouped `/api/categories` response to [CatalogController]
/// — no network. Same injection style as `_SeededChatService`.
class _FakeCatalogService extends CatalogService {
  _FakeCatalogService(this.grouped);
  final List<Map<String, dynamic>> grouped;

  @override
  Future<List<Map<String, dynamic>>> fetchGroupedCategories() async => grouped;
}

final _twoGroupCategories = <Map<String, dynamic>>[
  {
    'group': 'Home Repair',
    'categories': [
      {'id': 'c1', 'name': 'Plumbing', 'icon': '🔧', 'activeWorkerCount': 3},
      {'id': 'c2', 'name': 'Electrical', 'icon': '⚡', 'activeWorkerCount': 0},
    ],
  },
  {
    'group': 'Learning',
    'categories': [
      {'id': 'c3', 'name': 'Tutoring', 'icon': '📚', 'activeWorkerCount': 12},
      {'id': 'c4', 'name': 'Mystery Craft', 'icon': '🛸-not-a-real-icon', 'activeWorkerCount': 5},
    ],
  },
];

Widget _categoriesHarness(CatalogController c) {
  return MultiProvider(
    providers: [ChangeNotifierProvider<CatalogController>.value(value: c)],
    child: MaterialApp(
      home: const CategoriesScreen(),
      onGenerateRoute: (settings) =>
          MaterialPageRoute<void>(settings: settings, builder: (_) => const SizedBox.shrink()),
    ),
  );
}

/// Feeds fixed review data to [ReviewController] — no network. `fail: true`
/// makes both fetches throw (the "request failed" case, distinct from "no
/// reviews"). Same injection style as `_SeededChatService`.
class _FakeReviewService extends ReviewService {
  _FakeReviewService({this.summaryJson, this.reviewRows = const [], this.fail = false});
  final Map<String, dynamic>? summaryJson;
  final List<Map<String, dynamic>> reviewRows;
  final bool fail;

  @override
  Future<Map<String, dynamic>> getWorkerReviewSummary(String workerId) async {
    if (fail) throw Exception('Network unreachable');
    return summaryJson ??
        {'avgRating': null, 'total': 0, 'distribution': {'1': 0, '2': 0, '3': 0, '4': 0, '5': 0}};
  }

  @override
  Future<List<Map<String, dynamic>>> getWorkerReviews(String workerId) async {
    if (fail) throw Exception('Network unreachable');
    return reviewRows;
  }
}

Widget _reviewsHarness(ReviewController c, {String? workerId = 'w-1'}) {
  return MultiProvider(
    providers: [ChangeNotifierProvider<ReviewController>.value(value: c)],
    child: MaterialApp(
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        settings: RouteSettings(arguments: workerId == null ? null : {'workerId': workerId}),
        builder: (_) => const ReviewsScreen(),
      ),
    ),
  );
}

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

  testWidgets('Verification submit uploads both docs and lands on pending, never verified',
      (WidgetTester tester) async {
    final ws = _StubWorkerService();
    final v = VerificationController(auth: _NoNetworkAuthService(), workerService: ws)
      ..setIdDoc(Uint8List.fromList([1, 2, 3]))
      ..setInsuranceDoc(Uint8List.fromList([4, 5, 6]));

    await tester.pumpWidget(_verificationHarness(v));
    await tester.pumpAndSettle();
    expect(find.text('Not started'), findsOneWidget);

    await tester.tap(find.text('Submit for Review'));
    await tester.pumpAndSettle();

    expect(ws.govIdCalls, 1);
    expect(ws.insuranceCalls, 1);
    expect(v.status, VerificationStatus.pending);
    expect(find.text('Pending review'), findsWidgets);
    expect(find.text('Verified'), findsNothing);
  });

  test('A failed verification upload leaves the status unchanged and sets the error field', () async {
    final v = VerificationController(
      auth: _NoNetworkAuthService(),
      workerService: _StubWorkerService(fail: true),
    )
      ..setIdDoc(Uint8List.fromList([1]))
      ..setInsuranceDoc(Uint8List.fromList([2]));

    final ok = await v.submit();

    expect(ok, isFalse);
    expect(v.status, VerificationStatus.notStarted);
    expect(v.errorMessage, 'Upload rejected by server');
  });

  testWidgets('A rejected verification renders as Rejected with the upload cards re-enabled',
      (WidgetTester tester) async {
    final v = VerificationController(auth: _NoNetworkAuthService(), workerService: _StubWorkerService())
      ..hydrate('REJECTED');

    await tester.pumpWidget(_verificationHarness(v));
    await tester.pumpAndSettle();

    expect(v.status, VerificationStatus.rejected);
    expect(find.text('Rejected'), findsWidgets);
    expect(find.text('Verified'), findsNothing);
    // Upload cards are live again: the Submit button is shown for a rejected
    // worker, and canSubmit opens once both docs are re-attached.
    expect(find.text('Submit for Review'), findsOneWidget);
    v
      ..setIdDoc(Uint8List.fromList([9]))
      ..setInsuranceDoc(Uint8List.fromList([9]));
    expect(v.canSubmit, isTrue);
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

  testWidgets('Update payment screen explains Stripe checkout and collects no card fields',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: UpdatePaymentScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Card setup arrives with Stripe checkout'), findsOneWidget);
    expect(find.text('Save Card'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Each subscription status renders its own badge; PAST_DUE and CANCELED never read as Active',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const cases = <(String, String)>[
      ('INACTIVE', 'Inactive'),
      ('TRIALING', 'Trial'),
      ('ACTIVE', 'Active'),
      ('PAST_DUE', 'Past due'),
      ('CANCELED', 'Canceled'),
    ];

    for (final (apiStatus, badge) in cases) {
      final p = PaymentController(service: _FakeSubscriptionService(statusValue: apiStatus));
      await p.load();
      await tester.pumpWidget(_subscriptionHarness(p));
      await tester.pumpAndSettle();

      expect(find.text(badge), findsWidgets, reason: '$apiStatus should show "$badge"');
      if (apiStatus != 'ACTIVE') {
        expect(find.text('Active'), findsNothing, reason: '$apiStatus must not read as Active');
      }
    }
  });

  testWidgets('A successful cancel moves the subscription to canceled', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final p = PaymentController(service: _FakeSubscriptionService(statusValue: 'ACTIVE'));
    await tester.pumpWidget(_subscriptionHarness(p));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel subscription'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel it'));
    await tester.pumpAndSettle();

    expect(p.status, SubscriptionStatus.canceled);
    expect(find.text('Canceled'), findsWidgets);
  });

  testWidgets('A 409 cancel surfaces the error and leaves the status unchanged',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final p = PaymentController(
        service: _FakeSubscriptionService(statusValue: 'ACTIVE', cancelThrows: true));
    await tester.pumpWidget(_subscriptionHarness(p));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel subscription'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel it'));
    await tester.pumpAndSettle();

    expect(p.status, SubscriptionStatus.active);
    expect(p.errorMessage, 'No active subscription to cancel');
    expect(find.text('No active subscription to cancel'), findsOneWidget);
  });

  testWidgets('An empty invoice list renders the honest empty state', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final p = PaymentController(
        service: _FakeSubscriptionService(statusValue: 'ACTIVE', invoiceList: const []));
    await tester.pumpWidget(_subscriptionHarness(p));
    await tester.pumpAndSettle();

    expect(find.textContaining('No invoices yet'), findsOneWidget);
  });

  test('categoryIcon falls back to a neutral icon for an unknown name and emoji', () {
    expect(categoryIcon('Plumbing'), Icons.plumbing_outlined);
    expect(categoryIcon(null, '🔧'), Icons.plumbing_outlined);
    expect(categoryIcon('Totally Unknown Trade', '🛸'), Icons.category_outlined);
    expect(categoryIcon(null, null), Icons.category_outlined);
  });

  testWidgets('Categories screen renders one section per server group with API counts',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = CatalogController(catalog: _FakeCatalogService(_twoGroupCategories));
    await c.loadCategories();
    await tester.pumpWidget(_categoriesHarness(c));
    await tester.pumpAndSettle();

    // SLSectionLabel uppercases; category rows render the label as-is.
    expect(find.text('HOME REPAIR'), findsOneWidget);
    expect(find.text('LEARNING'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Tutoring'), findsOneWidget);
    expect(find.text('3 pros'), findsOneWidget);
    expect(find.text('0 pros'), findsNothing);
  });

  testWidgets('Categories search filters across all server groups', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = CatalogController(catalog: _FakeCatalogService(_twoGroupCategories));
    await c.loadCategories();
    await tester.pumpWidget(_categoriesHarness(c));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'tut');
    await tester.pumpAndSettle();

    expect(find.text('Tutoring'), findsOneWidget);
    expect(find.text('LEARNING'), findsOneWidget);
    expect(find.text('Plumbing'), findsNothing);
    expect(find.text('HOME REPAIR'), findsNothing); // group with no matches drops out
  });

  testWidgets('An unknown category icon string falls back instead of crashing',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = CatalogController(catalog: _FakeCatalogService(_twoGroupCategories));
    await c.loadCategories();
    await tester.pumpWidget(_categoriesHarness(c));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Mystery Craft'), findsOneWidget);
    expect(find.byIcon(Icons.category_outlined), findsWidgets);
  });

  testWidgets('Reviews screen shows the summary endpoint numbers, not the fetched page length',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = ReviewController(
      service: _FakeReviewService(
        summaryJson: {
          'avgRating': 4.5,
          'total': 12,
          'distribution': {'1': 1, '2': 0, '3': 1, '4': 2, '5': 8},
        },
        reviewRows: [
          {
            'id': 'r1',
            'rating': 5,
            'tags': ['On time'],
            'comment': 'Great work',
            'createdAt': '2026-08-20T10:00:00.000Z',
            'author': {'fullName': 'Jenna Torres'},
          },
          {
            'id': 'r2',
            'rating': 4,
            'tags': <String>[],
            'comment': 'Solid',
            'createdAt': '2026-08-01T10:00:00.000Z',
            'author': {'fullName': 'Rob Kim'},
          },
        ],
      ),
    );
    await c.load('w-1');
    await tester.pumpWidget(_reviewsHarness(c));
    await tester.pumpAndSettle();

    expect(find.text('4.5'), findsOneWidget); // summary avg, not computed from 2 rows
    expect(find.text('12 reviews'), findsWidgets); // summary total
    expect(find.text('2 reviews'), findsNothing); // never the fetched-page length
    expect(find.text('Jenna Torres'), findsOneWidget);
    expect(find.text('Great work'), findsOneWidget);
  });

  testWidgets('Reviews screen shows the error state when the fetch fails', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = ReviewController(service: _FakeReviewService(fail: true));
    await c.load('w-1');
    await tester.pumpWidget(_reviewsHarness(c));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load reviews"), findsOneWidget);
    expect(find.text('Network unreachable'), findsOneWidget);
    expect(find.text('No reviews yet'), findsNothing); // failure must not look like "no reviews"
  });

  testWidgets('Reviews screen shows the empty state (not the error state) for a worker with no reviews',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final c = ReviewController(service: _FakeReviewService());
    await c.load('w-1');
    await tester.pumpWidget(_reviewsHarness(c));
    await tester.pumpAndSettle();

    expect(find.text('No reviews yet'), findsOneWidget);
    expect(find.text("Couldn't load reviews"), findsNothing);
  });
}
