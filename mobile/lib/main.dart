import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_routes.dart';
import 'firebase_options.dart';
import 'models/models.dart';
import 'routes.dart';
import 'services/notification_service.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'widgets/booking_flow.dart';

/// Hosts the Navigator so app-wide overlays (the "pro accepted" toast) can be
/// inserted from outside any single screen's own BuildContext.
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Only disables real SMS verification when explicitly opted into via
    // `--dart-define=FIREBASE_TEST_PHONES=true` — every debug build used to
    // do this unconditionally, silently swallowing real SMS on a real device.
    const testPhonesEnabled = bool.fromEnvironment('FIREBASE_TEST_PHONES');
    if (kDebugMode && testPhonesEnabled) {
      await FirebaseAuth.instance.setSettings(appVerificationDisabledForTesting: true);
    }
  } catch (_) {}
  runApp(const ServLocalApp());
}

/// ServLocal — local services marketplace. Zero commission, cash direct.
class ServLocalApp extends StatelessWidget {
  const ServLocalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SessionState()
            ..onSessionEnded = () => _rootNavigatorKey.currentState
                ?.pushNamedAndRemoveUntil(Routes.splash, (route) => false),
        ),
        // Device-level setting, not per-user: survives logout.
      ],
      // Signing out bumps the epoch, which rebuilds every per-user controller
      // (and the navigator) from scratch — no previous user's bookings, chats or
      // addresses survive on the device, and no in-flight load can repopulate them.
      child: Selector<SessionState, int>(
        selector: (_, s) => s.epoch,
        builder: (context, epoch, child) => KeyedSubtree(key: ValueKey(epoch), child: child!),
        child: _perUserApp(),
      ),
    );
  }

  Widget _perUserApp() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SignupController()),
        ChangeNotifierProvider(create: (_) => BookingController()),
        ChangeNotifierProvider(create: (_) => JobController()),
        ChangeNotifierProvider(create: (_) => CatalogController()),
        ChangeNotifierProvider(create: (_) => AddressController()),
        ChangeNotifierProvider(create: (_) => WorkerProfileController()),
        ChangeNotifierProvider(create: (_) => ChatController()),
        ChangeNotifierProvider(create: (_) => VerificationController()),
        ChangeNotifierProvider(create: (_) => PaymentController()),
        ChangeNotifierProvider(create: (_) => CalendarController()),
        ChangeNotifierProvider(create: (_) => EarningsController()),
        ChangeNotifierProvider(create: (_) => GigController()),
        ChangeNotifierProvider(create: (_) => ReviewController()),
        ChangeNotifierProvider(create: (_) => ClientReviewController()),
        ChangeNotifierProvider(create: (_) => NotificationController()),
      ],
      child: Builder(
        builder: (context) {
          return MaterialApp(
            title: 'ServLocal',
            debugShowCheckedModeBanner: false,
            navigatorKey: _rootNavigatorKey,
            theme: SL.theme(),
            initialRoute: Routes.splash,
            routes: appRoutes,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              // Accessibility: honour the user's text-size setting but cap it so
              // large fonts never break fixed-height chrome.
              // Tablet / desktop: a centred column, wide enough to use the screen without stretching phone layouts.
              final isWide = mq.size.width >= 600;
              final columnWidth = isWide ? (mq.size.width * 0.6).clamp(480.0, 760.0) : mq.size.width;
              final scaled = MediaQuery(
                data: mq.copyWith(
                  // Screens that read MediaQuery.size must see the column, not the whole display.
                  size: Size(columnWidth, mq.size.height),
                  textScaler: mq.textScaler.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3),
                ),
                child: child ?? const SizedBox.shrink(),
              );
              // Phones: full-bleed. Tablet / desktop: the column sits on a neutral backdrop.
              final Widget content;
              if (!isWide) {
                content = scaled;
              } else {
                content = ColoredBox(
                  color: const Color(0xFF0C171C),
                  child: Center(
                    child: Container(
                      width: columnWidth,
                      height: double.infinity,
                      decoration: const BoxDecoration(
                        color: SL.bg,
                        boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 42)],
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: scaled,
                    ),
                  ),
                );
              }
              return _PushBootstrap(
                child: BookingAcceptanceWatcher(navigatorKey: _rootNavigatorKey, child: content),
              );
            },
          );
        },
      ),
    );
  }
}

/// Polls for bookings the client is waiting on and fires a "pro accepted"
/// toast the moment one flips from pending/proposed to confirmed, regardless
/// of which screen is currently on top. Mounted once near the app root
/// (inside [MaterialApp.builder]) rather than per-screen. Chat and the rest
/// of this REST-only backend already rely on polling rather than push /
/// WebSockets — this follows the same pattern.
class BookingAcceptanceWatcher extends StatefulWidget {
  const BookingAcceptanceWatcher({super.key, required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<BookingAcceptanceWatcher> createState() => _BookingAcceptanceWatcherState();
}

class _BookingAcceptanceWatcherState extends State<BookingAcceptanceWatcher> {
  Timer? _timer;
  Map<String, BookingStatus> _lastKnown = {};
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 25), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    final navState = widget.navigatorKey.currentState;
    final ctx = widget.navigatorKey.currentContext;
    if (navState == null || ctx == null) return;

    final session = ctx.read<SessionState>();
    if (session.user == null) return;

    final controller = ctx.read<BookingController>();
    try {
      await controller.loadBookings();
    } catch (_) {
      return;
    }

    final current = <String, BookingStatus>{
      for (final b in controller.upcomingBookings)
        if (b.id.isNotEmpty) b.id: b.status,
    };

    if (_seeded) {
      for (final entry in current.entries) {
        final prev = _lastKnown[entry.key];
        if (prev != null && prev != BookingStatus.confirmed && entry.value == BookingStatus.confirmed) {
          final overlay = navState.overlay;
          if (overlay == null) continue;
          Booking? booking;
          for (final b in controller.upcomingBookings) {
            if (b.id == entry.key) {
              booking = b;
              break;
            }
          }
          if (booking == null) continue;
          final acceptedBooking = booking;
          showBookingAcceptedToast(
            overlay,
            proName: acceptedBooking.pro.name.split(' ').first,
            whenLabel: '${acceptedBooking.dateLabel} · ${acceptedBooking.timeLabel}',
            onTap: () {
              controller.select(acceptedBooking);
              widget.navigatorKey.currentState?.pushNamed(Routes.bookingDetail);
            },
          );
        }
      }
    }
    _lastKnown = current;
    _seeded = true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Registers the phone for push (and loads the feed) each time a user signs in.
/// Sign-out rebuilds this widget with the per-user controllers, so it re-arms.
class _PushBootstrap extends StatefulWidget {
  const _PushBootstrap({required this.child});

  final Widget child;

  @override
  State<_PushBootstrap> createState() => _PushBootstrapState();
}

class _PushBootstrapState extends State<_PushBootstrap> {
  String? _startedFor;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  bool _launchChecked = false;

  bool _feedOpen = false;

  // A cold start from a tap fires both launchMessage and onOpened; open the feed once.
  void _openFeed() {
    if (_feedOpen) return;
    _feedOpen = true;
    _rootNavigatorKey.currentState?.pushNamed(Routes.notifications).whenComplete(() => _feedOpen = false);
  }

  /// A push that arrives while the app is open also refreshes the list it is about,
  /// so a new offer or booking change shows up without leaving and re-entering the screen.
  void _refreshFor(RemoteMessage m) {
    if (!mounted) return;
    final type = '${m.data['type'] ?? ''}';
    if (type.startsWith('booking_')) {
      context.read<BookingController>().loadBookings();
    } else if (type.startsWith('job_offer_')) {
      final jobs = context.read<JobController>();
      if (context.read<SessionState>().isPro) {
        jobs.loadJobBoard();
      } else {
        jobs.loadMyJobPosts();
      }
    }
  }

  @override
  void dispose() {
    _foregroundSub?.cancel();
    _openedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.select<SessionState, String?>((s) => s.user?.id);
    if (userId != null && userId != _startedFor) {
      _startedFor = userId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<NotificationController>().startPush();
        // Best effort: tap handling must never break startup (e.g. Firebase not ready).
        try {
          final service = NotificationService();
          _openedSub ??= service.onOpened.listen((_) => _openFeed());
          _foregroundSub ??= service.onForegroundMessage.listen(_refreshFor);
          if (!_launchChecked) {
            _launchChecked = true;
            service.launchMessage().then((m) {
              if (m != null && mounted) _openFeed();
            }).catchError((_) {});
          }
        } catch (_) {}
      });
    }
    return widget.child;
  }
}
