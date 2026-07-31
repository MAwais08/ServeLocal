# Gig ↔ Job-Post Marketplace: Connection Fixes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Consolidate the mobile app's discovery model to the two paths the product actually wants (Gigs: worker creates → client books; Job Posts: client creates → worker offers) and fix every broken or half-wired connection the audit found — gig persistence, gig photos, booking cancellation, worker job screens, the completion/review handoff, chat partner-threading, and profile honesty.

**Architecture:** This is entirely mobile-side UI/state wiring against the existing mock-data architecture — no backend changes. All fixes are synchronous mutations on existing `ChangeNotifier`s (`BookingController`, `ChatController`, `CatalogController`) or plain widget/argument-passing fixes, consistent with how every sibling method (`accept`, `decline`, `propose`) already works.

**Tech Stack:** Flutter/Dart, Provider (`ChangeNotifier` + `context.watch`/`context.read`), named routes (`Navigator.pushNamed` + `Routes` + `appRoutes` map — arguments are read per-screen via `ModalRoute.of(context)?.settings.arguments`, not via the route builder), `flutter_test` (plain `test()`/`testWidgets()`, no mocking library).

## Global Constraints

- No backend/API calls are introduced anywhere in this plan — every fix is a local, synchronous state mutation or plain widget wiring, matching the existing mock-data convention.
- Follow existing patterns exactly: argument-reading uses `ModalRoute.of(context)?.settings.arguments` in `didChangeDependencies` (for `StatefulWidget`s) or directly in `build()` (for `StatelessWidget`s) — the same pattern already used in `create_gig_screen.dart` and `worker_gig_details_screen.dart`.
- Reuse existing widgets (`SLCard`, `SLBadge`, `SLPill`, `SLHeaderPill`, `SLStatusBadge`, `SLPhotoPlaceholder`, `SLEmptyState`, `SLBanner`) — do not invent new shared widgets.
- `flutter analyze` must stay at its documented 2-issue baseline (both pre-existing `deprecated_member_use` infos in `client_account_screens.dart`, unrelated to this plan) after every task.
- Package name for test imports is `servlocal` (e.g. `package:servlocal/state/app_state.dart`).
- Never rename `booking_detail_screen.dart`, never touch the job-posts flow (post job → job board → offers → appointment), never add a shared Pro/Gig card widget — all explicitly out of scope per the spec.

---

### Task 1: Booking completion fields + controller lifecycle methods

**Files:**
- Modify: `mobile/lib/models/models.dart:85` (BookingStatus enum), `mobile/lib/models/models.dart:178-184` (Booking mutable fields)
- Modify: `mobile/lib/state/app_state.dart:277-280` (after `decline`), `mobile/lib/state/app_state.dart:304-309` (before `completeAndReview`)
- Test: `mobile/test/state/booking_controller_test.dart` (new)

**Interfaces:**
- Produces: `BookingStatus.awaitingClientReview`; `Booking.workerReviewed` (bool), `Booking.workerRatingOfClient` (int?), `Booking.workerReviewNote` (String?), `Booking.cashReceived` (double?); `BookingController.cancel(Booking b)`; `BookingController.workerComplete(Booking b, {required double cashReceived, required int rating, required String note})`.
- Consumed by: Task 7 (`cancel`), Task 10 (`workerComplete`, `awaitingClientReview`), Task 8 (`awaitingClientReview`/`declined` in list filtering).

- [ ] **Step 1: Add the new status and Booking fields**

In `mobile/lib/models/models.dart:85`, change:
```dart
enum BookingStatus { pending, confirmed, proposed, declined, past }
```
to:
```dart
enum BookingStatus { pending, confirmed, proposed, declined, awaitingClientReview, past }
```

In `mobile/lib/models/models.dart`, in the `Booking` class, after `bool reviewed = false; // client has left a review for the pro` (line 184), add:
```dart
  bool workerReviewed = false; // worker has left a review for the client
  int? workerRatingOfClient;
  String? workerReviewNote;
  double? cashReceived; // what the worker actually logged as collected
```

- [ ] **Step 2: Add `BookingController.cancel`**

In `mobile/lib/state/app_state.dart`, immediately after the existing `decline` method:
```dart
  void decline(Booking b) {
    b.status = BookingStatus.declined;
    notifyListeners();
  }
```
add:
```dart

  /// Client cancels their own booking — reuses [BookingStatus.declined] since
  /// [Booking.fromJson] already treats a backend 'CANCELLED' status the same
  /// way, and functionally both mean "this booking didn't happen."
  void cancel(Booking b) {
    b.status = BookingStatus.declined;
    notifyListeners();
  }
```

- [ ] **Step 3: Add `BookingController.workerComplete`**

In `mobile/lib/state/app_state.dart`, immediately *before* the existing `completeAndReview` method:
```dart
  /// Client marks the job done and leaves a review — moves it to Past (reviewed).
  void completeAndReview(Booking b) {
    b.status = BookingStatus.past;
    b.reviewed = true;
    notifyListeners();
  }
```
insert:
```dart
  /// Worker marks a confirmed job done, logging what they collected and
  /// rating the client — moves the booking to [BookingStatus.awaitingClientReview]
  /// until the client completes their side via [completeAndReview].
  void workerComplete(Booking b,
      {required double cashReceived, required int rating, required String note}) {
    b.cashReceived = cashReceived;
    b.workerRatingOfClient = rating;
    b.workerReviewNote = note;
    b.workerReviewed = true;
    b.status = BookingStatus.awaitingClientReview;
    notifyListeners();
  }

```

- [ ] **Step 4: Write the controller test**

Create `mobile/test/state/booking_controller_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('BookingController.cancel sets status to declined and notifies', () {
    final controller = BookingController();
    final booking = controller.bookings.first;
    var notified = false;
    controller.addListener(() => notified = true);

    controller.cancel(booking);

    expect(booking.status, BookingStatus.declined);
    expect(notified, isTrue);
  });

  test('BookingController.workerComplete records worker fields and moves to awaitingClientReview', () {
    final controller = BookingController();
    final booking = controller.bookings.first;

    controller.workerComplete(booking, cashReceived: 150, rating: 4, note: 'Great client');

    expect(booking.status, BookingStatus.awaitingClientReview);
    expect(booking.cashReceived, 150);
    expect(booking.workerRatingOfClient, 4);
    expect(booking.workerReviewNote, 'Great client');
    expect(booking.workerReviewed, isTrue);
  });

  test('BookingController.completeAndReview moves an awaitingClientReview booking to past', () {
    final controller = BookingController();
    final booking = controller.bookings.first;
    controller.workerComplete(booking, cashReceived: 100, rating: 5, note: '');

    controller.completeAndReview(booking);

    expect(booking.status, BookingStatus.past);
    expect(booking.reviewed, isTrue);
  });
}
```

- [ ] **Step 5: Run the test**

Run: `cd mobile && flutter test test/state/booking_controller_test.dart`
Expected: 3 tests PASS.

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/state/app_state.dart mobile/test/state/booking_controller_test.dart
git commit -m "feat: add awaitingClientReview status and worker-completion fields"
```

---

### Task 2: Gig photos field + per-worker review tagging in mock data

**Files:**
- Modify: `mobile/lib/models/models.dart:266-304` (ServiceGig)
- Modify: `mobile/lib/data/mock_data.dart:214-224` (Review class), `mobile/lib/data/mock_data.dart:707-726` (reviews seed list), `mobile/lib/data/mock_data.dart:752-883` (mockGigs seed list)

**Interfaces:**
- Produces: `ServiceGig.photos` (`List<Uint8List>`, default `const []`); `Review.workerName` (`String`, required named param); explicit `workerId` on all 6 seed `ServiceGig`s.
- Consumed by: Task 6 (`ServiceGig.photos`), Task 5 (`Review.workerName` filtering), Task 5 (`ServiceGig.workerId` filtering in `pro_profile_screen.dart`).

- [ ] **Step 1: Add `photos` to `ServiceGig`**

In `mobile/lib/models/models.dart`, in the `ServiceGig` constructor, add `this.photos = const [],` as the last named parameter (after `this.bookingsCount = 28,`), and add `List<Uint8List> photos;` as the last field (after `int bookingsCount;`). The file already imports `dart:typed_data` at the top, so no new import is needed.

- [ ] **Step 2: Add `workerName` to `Review`**

In `mobile/lib/data/mock_data.dart:214-224`, change:
```dart
class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      [this.tags = const []]);
  final String name;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String when;
  final String text;
  final List<String> tags;
}
```
to:
```dart
class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      {this.tags = const [], required this.workerName});
  final String name;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String when;
  final String text;
  final List<String> tags;
  final String workerName;
}
```
(Dart doesn't allow mixing positional-optional `[...]` and named `{...}` parameters, so `tags` becomes named too — every call site below is updated accordingly.)

- [ ] **Step 3: Tag the 6 seed reviews with a worker**

In `mobile/lib/data/mock_data.dart:707-726`, change the `reviews` list from positional `tags` args to named `tags:`/`workerName:` args. Content stays exactly the same — only the constructor call shape and the new `workerName` change:
```dart
  static const reviews = [
    Review('Jenna Torres', 'JT', SL.avatarOrange, 5, '2 days ago',
        'Showed up early, fixed our kitchen leak in 30 minutes, and cleaned up after. Paid in cash — no fees, no surprises.',
        tags: ['On time', 'Tidy'], workerName: 'Marcus Johnson'),
    Review('Robert Kim', 'RK', SL.avatarBlue, 5, '1 week ago',
        'Replaced our water heater the same day. Fair quote, no upsell — exactly what he said it would cost.',
        tags: ['Fair price', 'Fast'], workerName: 'Marcus Johnson'),
    Review('Maria Garcia', 'MG', SL.avatarPink, 4, '2 weeks ago',
        'Good work on the bathroom sink. Ran a little late but messaged me well ahead of time.',
        tags: ['Communicative'], workerName: 'Marcus Johnson'),
    Review('Tom Bradley', 'TB', SL.avatarGreen, 5, '3 weeks ago',
        'Emergency pipe burst near midnight — arrived within the hour and sorted it. A total lifesaver.',
        tags: ['Emergency', 'Reliable'], workerName: 'Marcus Johnson'),
    Review('Lisa Moore', 'LM', SL.avatarPurple, 5, 'last month',
        'Professional and friendly. Explained every step clearly before starting the job.',
        tags: ['Professional'], workerName: 'Sarah Chen'),
    Review('Dana Price', 'DP', SL.avatarTeal, 4, 'last month',
        'Solid job installing the new faucet. Clean finish — would happily book again.',
        tags: ['Quality work'], workerName: 'Daniel Park'),
  ];
```

- [ ] **Step 4: Give the 6 seed gigs an explicit `workerId`**

In `mobile/lib/data/mock_data.dart:752-883`, add a `workerId:` parameter to each of the 6 `mockGigs` entries, matching `MockData.pros`' index+1 (`pros[0]` Marcus Johnson = `'pro-1'`, `pros[2]` Amara Williams = `'pro-3'`, `pros[3]` Sarah Chen = `'pro-4'`, `pros[9]` Tariq Rahim = `'pro-10'`):
- `gig-1` (Marcus Johnson): add `workerId: 'pro-1',`
- `gig-2` (Marcus Johnson): add `workerId: 'pro-1',`
- `gig-3` (Sarah Chen): add `workerId: 'pro-4',`
- `gig-4` (Tariq Rahim): add `workerId: 'pro-10',`
- `gig-5` (Amara Williams): add `workerId: 'pro-3',`
- `gig-6` (Carlos Ruiz — note: no matching `Pro` entry exists in `MockData.pros` at all, a pre-existing content mismatch not introduced by this plan): add `workerId: 'pro-11',` — a unique id that won't collide with any real pro, so this gig simply won't surface via a worker-profile deep-dive (unchanged from today), only via Explore's gig grid.

Insert each `workerId:` line right after that gig's `reviewCount:` line.

- [ ] **Step 5: Verify**

Run: `cd mobile && flutter analyze`
Expected: still exactly the 2 pre-existing `deprecated_member_use` infos in `client_account_screens.dart`, no new errors.

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/data/mock_data.dart
git commit -m "feat: add gig photos field and tag seed reviews/gigs to real workers"
```

---

### Task 3: Extract `MyBookingsList` from `MyBookingsScreen`

**Files:**
- Modify: `mobile/lib/screens/client/my_bookings_screen.dart` (full rewrite, same directory/filename)
- Test: `mobile/test/screens/client/my_bookings_screen_test.dart` (new)

**Interfaces:**
- Consumes: nothing new (same `BookingController`/`JobController`/`MockData` this file already reads).
- Produces: `BookingTab` enum (unchanged, now file-level not state-private), `MyBookingsList` (new public `StatefulWidget`, constructor `MyBookingsList({required BookingTab tab})`) — the sole implementation of the Upcoming/Posted Jobs/Past rendering, so `MyBookingsScreen` and (in Task 4) `ExploreScreen`'s "My Bookings" tab both consume it instead of duplicating it.

This is a pure refactor — no behavioral change. `MyBookingsScreen` keeps its own `SLHeader`+tab-pills+`ClientNavBar`, but delegates all list rendering to the new `MyBookingsList` widget, which takes no header/nav of its own so it can be embedded elsewhere without duplicate chrome.

- [ ] **Step 1: Rewrite the file**

Replace the entire contents of `mobile/lib/screens/client/my_bookings_screen.dart` with:
```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

enum BookingTab { upcoming, postedJobs, past }

/// P — My Bookings (interactive tabs). Hosts [MyBookingsList] with its own
/// header/tab-pills and bottom nav for the standalone route.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  BookingTab _tab = BookingTab.upcoming;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final jobController = context.watch<JobController>();
    final upcoming = controller.upcoming;
    final past = controller.past;
    final posts = jobController.posts;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'My bookings',
                  showBack: Navigator.canPop(context),
                  bottom: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        SLHeaderPill('Upcoming (${upcoming.length})',
                            selected: _tab == BookingTab.upcoming,
                            onTap: () => setState(() => _tab = BookingTab.upcoming)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Posted Jobs (${posts.length})',
                            selected: _tab == BookingTab.postedJobs,
                            onTap: () => setState(() => _tab = BookingTab.postedJobs)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Past (${past.length + MockData.pastBookings.length})',
                            selected: _tab == BookingTab.past,
                            onTap: () => setState(() => _tab = BookingTab.past)),
                      ],
                    ),
                  ),
                ),
                Expanded(child: MyBookingsList(tab: _tab)),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.jobs),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Upcoming / Posted Jobs / Past booking-list content for a given [tab]
/// — shared by [MyBookingsScreen]'s standalone route and ExploreScreen's
/// "My Bookings" tab, so there is exactly one implementation of these lists,
/// not two. Each host supplies its own header/tab-pills/nav chrome and just
/// tells this widget which [tab] is selected.
class MyBookingsList extends StatefulWidget {
  const MyBookingsList({super.key, required this.tab});
  final BookingTab tab;

  @override
  State<MyBookingsList> createState() => _MyBookingsListState();
}

class _MyBookingsListState extends State<MyBookingsList> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // Brief simulated fetch so the skeleton loaders are visible on first open.
    Future<void>.delayed(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BookingController>();
    final jobController = context.watch<JobController>();
    if (_loading) return _skeletons();
    return switch (widget.tab) {
      BookingTab.upcoming => _upcomingList(context, controller.upcoming),
      BookingTab.postedJobs => _postedJobsList(context, jobController.posts),
      BookingTab.past => _pastList(context, controller.past),
    };
  }

  Widget _skeletons() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: const [
        SLSkeletonCard(),
        SizedBox(height: 12),
        SLSkeletonCard(),
        SizedBox(height: 12),
        SLSkeletonCard(),
      ],
    );
  }

  Widget _upcomingList(BuildContext context, List<Booking> upcoming) {
    if (upcoming.isEmpty) {
      return SLEmptyState(
        icon: Icons.event_available_outlined,
        title: 'No upcoming bookings',
        subtitle: 'Book a trusted local pro and your appointments will show up here.',
        action: SizedBox(
          width: 190,
          child: SLPrimaryButton('Explore pros',
              onTap: () => Navigator.pushNamed(context, Routes.explore)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      itemCount: upcoming.length,
      separatorBuilder: (_, index) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _upcomingCard(context, upcoming[i]),
    );
  }

  Widget _upcomingCard(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    final firstName = b.pro.name.split(' ').first;
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text(b.service, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              _statusBadge(b.status),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${b.dateLabel} · ${b.timeLabel}',
                    style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.label)),
                const SizedBox(height: 4),
                Text(b.address, style: SL.manrope(12.5, color: SL.body)),
                if (b.status == BookingStatus.pending) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 12, color: SL.amber),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text("Awaiting $firstName's confirmation",
                            overflow: TextOverflow.ellipsis,
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.amber)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (b.status == BookingStatus.proposed)
            _proposal(context, b, controller, firstName)
          else if (b.status == BookingStatus.awaitingClientReview)
            Column(
              children: [
                GestureDetector(
                  onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.review);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(11)),
                    child: Text('✓ Complete & Review', style: SL.sora(13, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: _cardBtn('View Details', filled: false, onTap: () {
                        controller.select(b);
                        Navigator.pushNamed(context, Routes.bookingDetail);
                      }),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _cardBtn('Message', filled: false,
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'partner': b.pro.name})),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: _cardBtn('View Details', filled: true, onTap: () {
                    controller.select(b);
                    Navigator.pushNamed(context, Routes.bookingDetail);
                  }),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _cardBtn('Message', filled: false,
                      onTap: () => Navigator.pushNamed(context, Routes.chat,
                          arguments: {'partner': b.pro.name})),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _proposal(BuildContext context, Booking b, BookingController controller, String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SL.teal.withValues(alpha: .25)),
          ),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$firstName suggested a new time: '),
              TextSpan(
                  text: '${b.proposedDate} · ${b.proposedTime}',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealText)),
            ]),
            style: SL.manrope(12, color: SL.body, height: 1.5),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _cardBtn('Accept new time', filled: true, onTap: () {
                controller.acceptProposal(b);
                slSnack(context, 'Booking confirmed for ${b.timeLabel}');
              }),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _cardBtn('Decline', filled: false, danger: true, onTap: () {
                controller.declineProposal(b);
                slSnack(context, 'Proposed time declined', icon: Icons.cancel_outlined);
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statusBadge(BookingStatus s) => switch (s) {
        BookingStatus.confirmed => const SLStatusBadge.confirmed(),
        BookingStatus.pending => const SLStatusBadge.requested(),
        BookingStatus.proposed => const SLStatusBadge.proposed(),
        BookingStatus.declined => const SLStatusBadge.declined(),
        BookingStatus.awaitingClientReview => const SLStatusBadge.confirmed(),
        BookingStatus.past => const SLStatusBadge.confirmed(),
      };

  Widget _cardBtn(String label,
      {required bool filled, bool danger = false, required VoidCallback onTap}) {
    final fg = danger ? SL.redDark : (filled ? Colors.white : SL.label);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? SL.teal : Colors.white,
          border: filled ? null : Border.all(color: danger ? SL.redBorder : SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label, style: SL.sora(13, color: fg)),
      ),
    );
  }

  Widget _reviewedCard(BuildContext context, Booking b) {
    return SLCard(
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(b.pro.initials, gradient: b.pro.gradient, size: 44),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.pro.name, style: SL.manrope(14, weight: FontWeight.w800)),
                    Text('${b.service} · ${b.dateLabel}', style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('\$${b.total.toStringAsFixed(0)}', style: SL.sora(14, weight: FontWeight.w800)),
                  Text('cash paid',
                      style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (b.status == BookingStatus.declined)
            Row(
              children: [
                _statusBadge(b.status),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('This booking was cancelled',
                      style: SL.manrope(12, color: SL.hint)),
                ),
              ],
            )
          else if (b.reviewed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 14, color: SL.teal),
                  const SizedBox(width: 6),
                  Text('Completed & reviewed',
                      style: SL.manrope(12, weight: FontWeight.w700, color: SL.tealText)),
                ],
              ),
            )
          else
            _cardBtn('Leave Review', filled: true, onTap: () {
              context.read<BookingController>().select(b);
              Navigator.pushNamed(context, Routes.review);
            }),
        ],
      ),
    );
  }

  Widget _postedJobsList(BuildContext context, List<JobPost> posts) {
    if (posts.isEmpty) {
      return SLEmptyState(
        icon: Icons.post_add_rounded,
        title: 'No active job posts',
        subtitle: 'Need help with a job? Post a job to receive direct cash offers from verified pros.',
        action: SizedBox(
          width: 190,
          child: SLPrimaryButton('+ Post a job',
              onTap: () => Navigator.pushNamed(context, Routes.postJob)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, Routes.postJob),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.2),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: SL.teal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_rounded, size: 22, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Post a new job', style: SL.manrope(14, weight: FontWeight.w800)),
                      Text('Describe what you need fixed to get instant offers',
                          style: SL.manrope(12, color: SL.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: SL.teal),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(child: const SLSectionLabel('Active job postings')),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, Routes.clientJobs),
              child: Text('View Dashboard →',
                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final job in posts) ...[
          SLCard(
            radius: 18,
            onTap: () => Navigator.pushNamed(context, Routes.clientJobs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(job.title, style: SL.sora(15, weight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text('${job.category} · ${job.location}',
                              style: SL.manrope(12, color: SL.muted)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: SL.green.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration:
                                const BoxDecoration(color: SL.green, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text('Active',
                              style: SL.manrope(11, weight: FontWeight.w800, color: SL.greenText)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (job.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    job.description,
                    style: SL.manrope(12.5, color: SL.label, height: 1.45),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: SL.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.payments_outlined, size: 16, color: SL.teal),
                      const SizedBox(width: 6),
                      Text(job.budget, style: SL.manrope(12.5, weight: FontWeight.w800)),
                      const Spacer(),
                      Text('${job.views} views · ', style: SL.manrope(11.5, color: SL.muted)),
                      Text('${job.offers} offers',
                          style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealText)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SLPrimaryButton(
                  'View ${job.offers} Pro Offers →',
                  onTap: () => Navigator.pushNamed(context, Routes.jobOffers),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _pastList(BuildContext context, List<Booking> past) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        for (final b in past) ...[
          _reviewedCard(context, b),
          const SizedBox(height: 12),
        ],
        for (final booking in MockData.pastBookings) ...[
          SLCard(
            radius: 18,
            child: Column(
              children: [
                Row(
                  children: [
                    SLAvatar(booking.initials, gradient: booking.gradient, size: 44),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(booking.name, style: SL.manrope(14, weight: FontWeight.w800)),
                          Text(booking.job, style: SL.manrope(12, color: SL.muted)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(booking.amount, style: SL.sora(14, weight: FontWeight.w800)),
                        Text('cash paid',
                            style: SL.manrope(10.5, weight: FontWeight.w700, color: SL.green)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          final matches = MockData.pros.where((p) => p.name == booking.name);
                          if (matches.isNotEmpty) {
                            context.read<BookingController>().startFor(matches.first);
                          }
                          Navigator.pushNamed(context, Routes.bookingTime);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.teal, width: 1.4),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text('Book Again', style: SL.sora(12.5, color: SL.teal)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pushNamed(context, Routes.review),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.border, width: 1.4),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text('Leave Review', style: SL.sora(12.5, color: SL.label)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
```

Note: this rewrite already includes both Task 8's declined-booking-badge fix (in `_reviewedCard`) and Task 10's `awaitingClientReview` gating and Task 11's chat-argument fix (in `_upcomingCard`) and the `awaitingClientReview` case in `_statusBadge` — folding them in now avoids writing this ~500-line file three more times in later tasks. Tasks 8, 10, and 11 reference these exact blocks as already-done and only touch other files.

- [ ] **Step 2: Write a smoke test for the unchanged behavior**

Create `mobile/test/screens/client/my_bookings_screen_test.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/my_bookings_screen.dart';
import 'package:servlocal/state/app_state.dart';

Widget _buildTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => JobController()),
    ],
    child: const MaterialApp(home: MyBookingsScreen()),
  );
}

void main() {
  testWidgets('MyBookingsScreen shows seeded upcoming bookings after the loading skeleton', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.text('My bookings'), findsOneWidget);
    expect(find.textContaining('Shower valve repair'), findsOneWidget);
  });

  testWidgets('MyBookingsScreen switches to Posted Jobs tab and shows seeded posts', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Posted Jobs'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kitchen sink leak repair'), findsOneWidget);
  });
}
```

- [ ] **Step 3: Run the tests**

Run: `cd mobile && flutter test test/screens/client/my_bookings_screen_test.dart test/screens/client/explore_screen_test.dart`
Expected: all PASS (the pre-existing `explore_screen_test.dart` is unaffected by this task, confirming the refactor didn't disturb Explore — Task 4 is what actually rewires Explore to consume `MyBookingsList`).

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/screens/client/my_bookings_screen.dart mobile/test/screens/client/my_bookings_screen_test.dart
git commit -m "refactor: extract MyBookingsList so booking lists have one implementation"
```

---

### Task 4: Explore screen consolidation — 2-tab Browse Gigs / My Bookings + category filter

**Files:**
- Modify: `mobile/lib/screens/client/explore_screen.dart` (tabs, header, body, `_GigCard`'s "View Full Worker Profile" fix, `_showGigDetailSheet` → public `showGigDetailSheet`)
- Modify: `mobile/lib/screens/client/categories_screen.dart:129`

**Interfaces:**
- Consumes: `MyBookingsList`/`BookingTab` (Task 3), `CatalogController.view(Pro pro)` (already exists, `app_state.dart:173-176`).
- Produces: `showGigDetailSheet(BuildContext, ServiceGig)` (renamed from private `_showGigDetailSheet`, now public so Task 5 can call it from `pro_profile_screen.dart`).

- [ ] **Step 1: Rename the tab enum and its two values, add the My Bookings tab state**

In `mobile/lib/screens/client/explore_screen.dart:24`, change:
```dart
enum ExploreTab { gigs, directBookings }
```
to:
```dart
enum ExploreTab { gigs, myBookings }
```
Add `import 'my_bookings_screen.dart';` at the top and a new field in `_ExploreScreenState`:
```dart
  BookingTab _bookingsTab = BookingTab.upcoming;
```
Update every reference to `ExploreTab.directBookings` in this file to `ExploreTab.myBookings` (the segmented-control `onTap` and the two label conditions in `_header()`, and the `build()` conditional).

- [ ] **Step 2: Add category-argument reading**

In `_ExploreScreenState`, add:
```dart
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['category'] is String) {
        _categoryFilter = args['category'] as String;
        _exploreTab = ExploreTab.gigs;
      }
      _initialized = true;
    }
  }
```
(placed right after the existing field declarations, before `dispose()`).

- [ ] **Step 3: Replace the "Direct Bookings" body with `MyBookingsList`**

In `build()`, change:
```dart
                Expanded(
                  child: _exploreTab == ExploreTab.gigs
                      ? (_gigsResults.isEmpty
                          ? _empty()
                          : ListView(
                              ...
                            ))
                      : _directBookingsView(context),
                ),
```
so the final branch reads `: MyBookingsList(tab: _bookingsTab),`.

Delete the entire `_directBookingsView`, `_upcomingCard`, `_proposal`, `_statusBadge`, `_cardBtn`, `_reviewedCard`, `_pastMockCard` methods from this file (lines 957–1310) — their logic now lives in `MyBookingsList` (Task 3), and this was the exact duplicate implementation the spec calls out. This also removes this file's two `Routes.chat` call sites (formerly inside the deleted `_upcomingCard`) — nothing further is needed for those in Task 11.

- [ ] **Step 4: Rename the segmented-control labels and add the My Bookings tab-pill row**

In `_header()`, change the two segment labels:
```dart
                        Text(
                          'Service Gigs',
```
→
```dart
                        Text(
                          'Browse Gigs',
```
and
```dart
                        Text(
                          'Direct Bookings',
```
→
```dart
                        Text(
                          'My Bookings',
```

Immediately after the existing:
```dart
          if (_exploreTab == ExploreTab.gigs) ...[
            const SizedBox(height: 16),
            // Search Bar & Filter Action Button
            ...
          ],
```
block, add a sibling block so the header shows Upcoming/Posted Jobs/Past pills when the My Bookings tab is active:
```dart
          if (_exploreTab == ExploreTab.myBookings) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    SLHeaderPill('Upcoming',
                        selected: _bookingsTab == BookingTab.upcoming,
                        onTap: () => setState(() => _bookingsTab = BookingTab.upcoming)),
                    const SizedBox(width: 8),
                    SLHeaderPill('Posted Jobs',
                        selected: _bookingsTab == BookingTab.postedJobs,
                        onTap: () => setState(() => _bookingsTab = BookingTab.postedJobs)),
                    const SizedBox(width: 8),
                    SLHeaderPill('Past',
                        selected: _bookingsTab == BookingTab.past,
                        onTap: () => setState(() => _bookingsTab = BookingTab.past)),
                  ],
                ),
              ),
            ),
          ],
```

- [ ] **Step 5: Fix "View Full Worker Profile" to seed `CatalogController`**

In the bottom sheet built by `_showGigDetailSheet` (renamed in Step 7), change:
```dart
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          final bookingCtl = context.read<BookingController>();
                          bookingCtl.startFor(Pro(
                            name: gig.workerName,
                            initials: gig.workerAvatar,
                            gradient: SL.avatarTeal,
                            trade: gig.category,
                            rating: gig.workerRating.toString(),
                            reviews: '${gig.reviewCount} reviews',
                            distance: '2.5 mi',
                            response: gig.turnaround,
                            price: gig.price,
                            bio: gig.workerBio,
                          ));
                          Navigator.pushNamed(context, Routes.proProfile);
                        },
```
to:
```dart
                      GestureDetector(
                        onTap: () {
                          Navigator.pop(ctx);
                          context.read<CatalogController>().view(Pro(
                            name: gig.workerName,
                            initials: gig.workerAvatar,
                            gradient: SL.avatarTeal,
                            trade: gig.category,
                            rating: gig.workerRating.toString(),
                            reviews: '${gig.reviewCount} reviews',
                            distance: '2.5 mi',
                            response: gig.turnaround,
                            price: gig.price,
                            bio: gig.workerBio,
                          ));
                          Navigator.pushNamed(context, Routes.proProfile);
                        },
```
(`ProProfileScreen` reads `context.watch<CatalogController>().viewing`, not the booking draft's pro — this was the actual bug).

- [ ] **Step 6: Category taps pass the category as a route argument**

In `mobile/lib/screens/client/categories_screen.dart:129`, change:
```dart
              onTap: () => Navigator.pushNamed(context, Routes.explore),
```
to:
```dart
              onTap: () => Navigator.pushNamed(context, Routes.explore,
                  arguments: {'category': cats[i].label}),
```

- [ ] **Step 7: Make the gig-detail bottom sheet public**

In `mobile/lib/screens/client/explore_screen.dart`, rename the top-level function:
```dart
void _showGigDetailSheet(BuildContext context, ServiceGig gig) {
```
to:
```dart
void showGigDetailSheet(BuildContext context, ServiceGig gig) {
```
and update its one call site in `_GigCard` (`onTapDetail: () => _showGigDetailSheet(context, gig)`) to `onTapDetail: () => showGigDetailSheet(context, gig)`. This makes it callable from `pro_profile_screen.dart` in Task 5.

- [ ] **Step 8: Verify existing behavior is preserved**

Run: `cd mobile && flutter test test/screens/client/explore_screen_test.dart`
Expected: PASS unchanged (the tune-icon/filter-sheet flow this test covers is untouched).

Run: `cd mobile && flutter analyze`
Expected: still exactly the 2-issue baseline.

- [ ] **Step 9: Commit**

```bash
git add mobile/lib/screens/client/explore_screen.dart mobile/lib/screens/client/categories_screen.dart
git commit -m "feat: consolidate Explore into Browse Gigs / My Bookings, wire category filter"
```

---

### Task 5: Worker-profile honesty — real gigs, scoped reviews, verification-gated badges

**Files:**
- Modify: `mobile/lib/screens/client/pro_profile_screen.dart`
- Modify: `mobile/lib/screens/client/reviews_screen.dart`
- Modify: `mobile/lib/screens/worker/worker_profile_screen.dart:126-127`

**Interfaces:**
- Consumes: `ServiceGig.workerName`/`Review.workerName` (Task 2), `showGigDetailSheet` (Task 4), `VerificationController.status` (already exists, `app_state.dart:679-682`).
- Produces: `ReviewsScreen` now requires a `workerName` argument via route arguments.

- [ ] **Step 1: Show the worker's real gigs instead of 3 hardcoded rows**

In `mobile/lib/screens/client/pro_profile_screen.dart`, add imports:
```dart
import '../../models/models.dart';
import 'explore_screen.dart';
```

Replace:
```dart
                              Text('Services & pricing', style: SL.sora(15.5)),
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: SL.cardShadow,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: const [
                                    _ServiceRow('Leak & pipe repair', r'from $95'),
                                    _ServiceRow('Water heater install', r'from $280'),
                                    _ServiceRow('Drain unclogging', r'from $120', divider: false),
                                  ],
                                ),
                              ),
```
with:
```dart
                              Text('Services & pricing', style: SL.sora(15.5)),
                              const SizedBox(height: 10),
                              Builder(builder: (context) {
                                final gigs =
                                    MockData.mockGigs.where((g) => g.workerName == pro.name).toList();
                                if (gigs.isEmpty) {
                                  return SLCard(
                                    child: Text('No gigs listed yet.',
                                        style: SL.manrope(13, color: SL.hint)),
                                  );
                                }
                                return Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: SL.cardShadow,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < gigs.length; i++)
                                        _GigRow(
                                          gig: gigs[i],
                                          divider: i != gigs.length - 1,
                                          onTapDetail: () => showGigDetailSheet(context, gigs[i]),
                                          onTapBook: () {
                                            final bookingCtl = context.read<BookingController>();
                                            bookingCtl.startFor(pro);
                                            bookingCtl.update((d) { d.issueType = gigs[i].title; });
                                            Navigator.pushNamed(context, Routes.bookingTime);
                                          },
                                        ),
                                    ],
                                  ),
                                );
                              }),
```
(filtering by `workerName == pro.name` rather than `ServiceGig.workerId`, since `Pro` has no `workerId` field of its own — it's keyed by `name` everywhere else in this codebase, e.g. `CatalogController`'s favourites `Set<String>`; `workerId` on `ServiceGig`, added in Task 2, is used instead for the worker's *own* "My Gigs" filtering where a real signed-in-worker id will eventually exist).

Add a new `_GigRow` widget in the same file, and delete the now-unused `_ServiceRow` class:
```dart
class _GigRow extends StatelessWidget {
  const _GigRow({
    required this.gig,
    required this.divider,
    required this.onTapDetail,
    required this.onTapBook,
  });
  final ServiceGig gig;
  final bool divider;
  final VoidCallback onTapDetail;
  final VoidCallback onTapBook;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onTapDetail,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(gig.title, style: SL.manrope(13.5, weight: FontWeight.w700)),
                  Text(gig.price, style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onTapBook,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(10)),
              child: Text('Book', style: SL.sora(12, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Remove the generic profile-level "Book Now"; keep the chat CTA**

Replace `_bottomBar`'s body:
```dart
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Visit fee', style: SL.manrope(11, color: SL.hint)),
                Text(pro.price, style: SL.sora(19, weight: FontWeight.w800)),
              ],
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, Routes.chat),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  border: Border.all(color: SL.teal, width: 1.4),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: SL.teal),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () {
                context.read<BookingController>().startFor(pro);
                Navigator.pushNamed(context, Routes.bookingTime);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                decoration: BoxDecoration(
                  color: SL.teal,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: SL.ctaShadow,
                ),
                child: Text('Book Now', style: SL.sora(14.5, color: Colors.white)),
              ),
            ),
          ],
        ),
```
with (each gig row above now owns its own "Book" action, so the bottom bar becomes a single full-width message CTA, matching the pattern already used in `booking_confirmed_screen.dart`'s `SLOutlineButton('Message $firstName', ...)`; this is also the fix for this file's one `Routes.chat` call site, so Task 11 does not touch this file):
```dart
        child: GestureDetector(
          onTap: () => Navigator.pushNamed(context, Routes.chat, arguments: {'partner': pro.name}),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SL.teal,
              borderRadius: BorderRadius.circular(13),
              boxShadow: SL.ctaShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                Text('Message ${pro.name.split(' ').first}', style: SL.sora(14.5, color: Colors.white)),
              ],
            ),
          ),
        ),
```

- [ ] **Step 3: Gate the 4 verification badges on real status**

Replace:
```dart
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: const [
                                    SLBadge('Verified',
                                        color: SL.tealDeep, icon: Icons.check_rounded),
                                    SizedBox(width: 7),
                                    _WhiteBadge(icon: Icons.shield_outlined, label: 'BG Checked'),
                                    SizedBox(width: 7),
                                    _WhiteBadge(label: 'Licensed'),
                                    SizedBox(width: 7),
                                    _WhiteBadge(label: 'Insured'),
                                  ],
                                ),
                              ),
```
with:
```dart
                              Builder(builder: (context) {
                                final verified = context.watch<VerificationController>().status ==
                                    VerificationStatus.verified;
                                if (!verified) return const SizedBox.shrink();
                                return SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: const [
                                      SLBadge('Verified',
                                          color: SL.tealDeep, icon: Icons.check_rounded),
                                      SizedBox(width: 7),
                                      _WhiteBadge(icon: Icons.shield_outlined, label: 'BG Checked'),
                                      SizedBox(width: 7),
                                      _WhiteBadge(label: 'Licensed'),
                                      SizedBox(width: 7),
                                      _WhiteBadge(label: 'Insured'),
                                    ],
                                  ),
                                );
                              }),
```
(`VerificationController` is a single app-wide controller, not keyed per-worker in this mock-data setup — gating all four together on that one status, per the spec, rather than inventing a per-worker verification field).

- [ ] **Step 4: Real review count and "See all" passes the worker's name**

Replace the hardcoded `'340+'` stat:
```dart
                                    SLStatCell(pro.rating, 'Rating', valueColor: SL.teal),
                                    SLStatCell(pro.reviews, 'Reviews'),
                                    const SLStatCell('340+', 'Jobs done', divider: false),
```
with:
```dart
                                    SLStatCell(pro.rating, 'Rating', valueColor: SL.teal),
                                    SLStatCell(pro.reviews, 'Reviews'),
                                    SLStatCell(
                                        '${MockData.mockGigs.where((g) => g.workerName == pro.name).fold(0, (s, g) => s + g.bookingsCount)}',
                                        'Jobs done',
                                        divider: false),
```
Change the "See all" link:
```dart
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews),
```
to:
```dart
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews,
                                        arguments: {'workerName': pro.name}),
```
Replace the single hardcoded review `SLCard` beneath it with a loop over up to 2 real, filtered reviews:
```dart
                              Builder(builder: (context) {
                                final workerReviews = MockData.reviews
                                    .where((r) => r.workerName == pro.name)
                                    .take(2)
                                    .toList();
                                if (workerReviews.isEmpty) {
                                  return SLCard(
                                    child: Text('No reviews yet.',
                                        style: SL.manrope(13, color: SL.hint)),
                                  );
                                }
                                return Column(
                                  children: [
                                    for (final r in workerReviews) ...[
                                      SLCard(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                    child: Text(r.name,
                                                        style: SL.manrope(13.5,
                                                            weight: FontWeight.w800))),
                                                Text(r.when, style: SL.manrope(11.5, color: SL.hint)),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            SLStars(filled: r.rating, size: 12),
                                            const SizedBox(height: 7),
                                            Text(r.text,
                                                style: SL.manrope(12.5, color: SL.body, height: 1.55)),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                    ],
                                  ],
                                );
                              }),
```

- [ ] **Step 5: `ReviewsScreen` reads and filters by `workerName`**

Replace the start of `mobile/lib/screens/client/reviews_screen.dart`'s `build()`:
```dart
  @override
  Widget build(BuildContext context) {
    const reviews = MockData.reviews;
    final total = reviews.length;
```
with:
```dart
  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final workerName = args is Map ? args['workerName'] as String? : null;
    final reviews = workerName == null
        ? MockData.reviews
        : MockData.reviews.where((r) => r.workerName == workerName).toList();
    final total = reviews.length;
```
(`reviews` is now computed, not `const` — everything below that already reads `reviews`/`total`/`sum`/`avg`/`dist` is unchanged).

- [ ] **Step 6: `worker_profile_screen.dart`'s "My Reviews" row passes the signed-in worker's own name**

In `mobile/lib/screens/worker/worker_profile_screen.dart`, add `import '../../data/mock_data.dart';`. Give `_row` an optional `arguments` parameter:
```dart
  Widget _row(BuildContext context, IconData icon, String label, String? badge,
      String? route,
      {Color badgeColor = SL.hint, bool divider = true, Map<String, dynamic>? arguments}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: route == null
          ? () => slSnack(context, '$label — coming soon')
          : () => Navigator.pushNamed(context, route, arguments: arguments),
```
Change the "My Reviews" row call at `:126-127`:
```dart
                            _row(context, Icons.star_border_rounded, 'My Reviews', '127',
                                Routes.reviews),
```
to:
```dart
                            _row(context, Icons.star_border_rounded, 'My Reviews',
                                '${MockData.reviews.where((r) => r.workerName == name).length}',
                                Routes.reviews,
                                arguments: {'workerName': name}),
```

- [ ] **Step 7: Verify**

Run: `cd mobile && flutter analyze`
Expected: still exactly the 2-issue baseline.

Run: `cd mobile && flutter test`
Expected: full suite passes (no test currently asserts on the removed `'340+'`/`_ServiceRow` hardcoding).

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/screens/client/pro_profile_screen.dart mobile/lib/screens/client/reviews_screen.dart mobile/lib/screens/worker/worker_profile_screen.dart
git commit -m "feat: worker profile shows real gigs, scoped reviews, and gated verification badges"
```

---

### Task 6: Gig photos end-to-end + gig-detail honesty

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart` (photo picker + real persistence)
- Modify: `mobile/lib/screens/client/explore_screen.dart` (`_GigCard` + `showGigDetailSheet` photo display)
- Modify: `mobile/lib/screens/worker/worker_gig_details_screen.dart` (photo display, real analytics fields, real reviews)

**Interfaces:**
- Consumes: `ServiceGig.photos` (Task 2), `pickImageBytes` (`utils/image_pick.dart`, already exists), `Review.workerName` (Task 2).

- [ ] **Step 1: New gigs persist into the real shared list**

In `mobile/lib/screens/worker/create_gig_screen.dart`, add `import 'dart:typed_data';`, `import '../../data/mock_data.dart';`, and `import '../../utils/image_pick.dart';`. In `_save()`'s `else` branch (new-gig path), change:
```dart
      final newGig = ServiceGig(
        id: 'gig-${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        category: _category,
        price: '\$$priceStr',
        priceType: _priceType,
        turnaround: _turnaround,
        description: desc.isEmpty ? 'Professional $_category service delivered with high quality.' : desc,
        whatsIncluded: List.from(_points),
        workerName: 'Marcus Johnson',
        workerAvatar: 'MJ',
        workerRating: 5.0,
        reviewCount: 1,
        workerId: 'pro-me',
        workerBio: 'Master Plumber & Local Service Pro.',
      );

      slSnack(context, 'Gig "$title" published successfully!');
      Navigator.pop(context, newGig);
```
to:
```dart
      final newGig = ServiceGig(
        id: 'gig-${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        category: _category,
        price: '\$$priceStr',
        priceType: _priceType,
        turnaround: _turnaround,
        description: desc.isEmpty ? 'Professional $_category service delivered with high quality.' : desc,
        whatsIncluded: List.from(_points),
        workerName: 'Marcus Johnson',
        workerAvatar: 'MJ',
        workerRating: 5.0,
        reviewCount: 1,
        workerId: 'pro-me',
        workerBio: 'Master Plumber & Local Service Pro.',
        photos: List.from(_photos),
      );
      MockData.mockGigs.insert(0, newGig);

      slSnack(context, 'Gig "$title" published successfully!');
      Navigator.pop(context, newGig);
```
Also update the edit branch — change:
```dart
      _existingGig!.whatsIncluded = List.from(_points);

      slSnack(context, 'Gig "$title" updated successfully!');
```
to:
```dart
      _existingGig!.whatsIncluded = List.from(_points);
      _existingGig!.photos = List.from(_photos);

      slSnack(context, 'Gig "$title" updated successfully!');
```

- [ ] **Step 2: Seed and mutate `_photos` alongside the existing `_points` pattern**

Add a field `List<Uint8List> _photos = [];` next to the existing `List<String> _points = [];`. In `didChangeDependencies()`, seed it from the existing gig when editing:
```dart
      if (args is ServiceGig) {
        _existingGig = args;
        _category = args.category;
        _priceType = args.priceType;
        _turnaround = args.turnaround;
        _points = List.from(args.whatsIncluded);
        _photos = List.from(args.photos);
        _titleCtl = TextEditingController(text: args.title);
```
(new gigs keep the default empty `_photos = []` from the field initializer — no change needed to the `else` branch).

- [ ] **Step 3: Add the photo-picker UI**

In `create_gig_screen.dart`'s `build()`, mirroring `post_job_screen.dart`'s exact photo-grid pattern, add a new field section right after the `'Gig Detailed Description'` `SLTextField` and before the publish button:
```dart
                      const SizedBox(height: 16),
                      const SLFieldLabel('Photos'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 8,
                        children: [
                          for (final photo in _photos)
                            SizedBox(
                              width: 70,
                              height: 70,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    bottom: 0,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(photo, width: 64, height: 64, fit: BoxFit.cover),
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: GestureDetector(
                                      onTap: () => setState(() => _photos.remove(photo)),
                                      child: Container(
                                        width: 19,
                                        height: 19,
                                        decoration:
                                            const BoxDecoration(color: SL.navy, shape: BoxShape.circle),
                                        child: const Icon(Icons.close_rounded, size: 11, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          GestureDetector(
                            onTap: () async {
                              final bytes = await pickImageBytes(context);
                              if (bytes != null) setState(() => _photos.add(bytes));
                            },
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFB9C6CD), width: 1.8),
                              ),
                              child: const Icon(Icons.add_rounded, size: 17, color: SL.hint),
                            ),
                          ),
                        ],
                      ),
```

- [ ] **Step 4: Display the photo (or a placeholder) on `_GigCard`**

In `mobile/lib/screens/client/explore_screen.dart`'s `_GigCard.build()`, add as the very first child of the outer `Column`:
```dart
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: gig.photos.isEmpty
                ? const SLPhotoPlaceholder(height: 120, radius: 14)
                : Image.memory(gig.photos.first, height: 120, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 12),
```
(directly before the existing `Row(children: [category badge, ..., price])`).

- [ ] **Step 5: Display the photo on the client gig-detail bottom sheet**

In `showGigDetailSheet`'s `ListView`, add the same block right after the category/price `Row` and its `const SizedBox(height: 14)`, before `Text(gig.title, ...)`:
```dart
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: gig.photos.isEmpty
                      ? const SLPhotoPlaceholder(height: 160, radius: 16)
                      : Image.memory(gig.photos.first, height: 160, width: double.infinity, fit: BoxFit.cover),
                ),
                const SizedBox(height: 14),
```

- [ ] **Step 6: Display the photo on the worker's gig-detail screen**

In `mobile/lib/screens/worker/worker_gig_details_screen.dart`'s `ListView`, add the same block right after the category/price `Row` and its `const SizedBox(height: 14)`, before `Text(gig.title, ...)`:
```dart
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: gig.photos.isEmpty
                            ? const SLPhotoPlaceholder(height: 160, radius: 16)
                            : Image.memory(gig.photos.first, height: 160, width: double.infinity, fit: BoxFit.cover),
                      ),
                      const SizedBox(height: 14),
```

- [ ] **Step 7: Read real `viewsCount`/`bookingsCount` instead of the date-range multiplier**

In `worker_gig_details_screen.dart`'s `build()`, remove the fabricated multiplier:
```dart
    // Multipliers for filtering stats
    int viewMult = _selectedRange == DateFilterRange.today ? 12 : (_selectedRange == DateFilterRange.thisMonth ? 284 : 410);
    int bookingMult = _selectedRange == DateFilterRange.today ? 2 : (_selectedRange == DateFilterRange.thisMonth ? 42 : 65);
    int earnings = bookingMult * 95;
```
and replace every use of `viewMult`/`bookingMult`/`earnings` in the three `_metricStatTile` calls with the gig's real fields:
```dart
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.ads_click_rounded,
                                label: 'Clicks / Views',
                                value: '${gig.viewsCount}',
                              ),
                            ),
                            Container(width: 1, height: 32, color: SL.divider),
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.calendar_month_outlined,
                                label: 'Bookings',
                                value: '${gig.bookingsCount}',
                              ),
                            ),
                            Container(width: 1, height: 32, color: SL.divider),
                            Expanded(
                              child: _metricStatTile(
                                icon: Icons.payments_outlined,
                                label: 'Cash Earnings',
                                value: '\$${gig.bookingsCount * 95}',
                                iconColor: SL.teal,
                              ),
                            ),
```
The Today/This Month/Custom Date filter chips remain in place but no longer change these three numbers — `ServiceGig` only tracks one aggregate count, not a per-range breakdown, so there is no honest per-range number to show.

- [ ] **Step 8: Real reviews (or nothing) instead of the two hardcoded review cards**

Replace:
```dart
                      const SizedBox(height: 10),

                      _reviewCard(
                        clientInitials: 'SJ',
                        clientName: 'Sarah Jenkins',
                        date: '2 days ago',
                        rating: 5,
                        reviewText: 'Marcus fixed our emergency pipe leak in less than an hour! Arrived right on time and paid cash directly. Exceptional work.',
                      ),
                      const SizedBox(height: 10),
                      _reviewCard(
                        clientInitials: 'JT',
                        clientName: 'Jenna Torres',
                        date: '1 week ago',
                        rating: 5,
                        reviewText: 'Super professional tankless water heater installation. Highly recommended plumber in SF!',
                      ),
```
with:
```dart
                      const SizedBox(height: 10),
                      Builder(builder: (context) {
                        final gigReviews =
                            MockData.reviews.where((r) => r.workerName == gig.workerName).take(2).toList();
                        if (gigReviews.isEmpty) {
                          return Text('No reviews yet for this gig.',
                              style: SL.manrope(13, color: SL.hint));
                        }
                        return Column(
                          children: [
                            for (var i = 0; i < gigReviews.length; i++) ...[
                              _reviewCard(
                                clientInitials: gigReviews[i].initials,
                                clientName: gigReviews[i].name,
                                date: gigReviews[i].when,
                                rating: gigReviews[i].rating,
                                reviewText: gigReviews[i].text,
                              ),
                              if (i != gigReviews.length - 1) const SizedBox(height: 10),
                            ],
                          ],
                        );
                      }),
```
and replace the hardcoded average next to the section header:
```dart
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 16, color: SL.amber),
                              const SizedBox(width: 4),
                              Text('4.9 ★', style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
```
with:
```dart
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 16, color: SL.amber),
                              const SizedBox(width: 4),
                              Text('${gig.workerRating} ★',
                                  style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
```
(`worker_gig_details_screen.dart` already imports `../../data/mock_data.dart` — no new import needed).

- [ ] **Step 9: Manual verification**

Run: `cd mobile && flutter analyze` — expect the unchanged 2-issue baseline.
Manually: `flutter run`, sign in as a worker, create a new gig with a photo, confirm it appears with that photo in the worker's "My Gigs" tab, in Explore's "Browse Gigs" grid, and on the worker's own profile (Task 5); open its detail view and confirm the stat tiles show the gig's real `viewsCount`/`bookingsCount` rather than a number that changes when tapping Today/This Month/Custom Date.

- [ ] **Step 10: Commit**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/lib/screens/client/explore_screen.dart mobile/lib/screens/worker/worker_gig_details_screen.dart
git commit -m "feat: gig photos end-to-end, real analytics fields, real gig reviews"
```

---

### Task 7: Client-side booking cancel becomes real; Reschedule removed

**Files:**
- Modify: `mobile/lib/screens/client/booking_detail_screen.dart`

**Interfaces:**
- Consumes: `BookingController.cancel(Booking b)` (Task 1).

- [ ] **Step 1: Delete the Reschedule button, make Cancel full-width, and fix this file's `Routes.chat` call site**

Replace:
```dart
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => slSnack(context, 'Reschedule request sent'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: SL.teal, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('Reschedule', style: SL.sora(13, color: SL.teal)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _confirmCancel(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: SL.redBorder, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('Cancel Booking', style: SL.sora(13, color: SL.redDark)),
                          ),
                        ),
                      ),
                    ],
                  ),
```
with:
```dart
                  GestureDetector(
                    onTap: () => _confirmCancel(context, booking),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: SL.redBorder, width: 1.4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text('Cancel Booking', style: SL.sora(13, color: SL.redDark)),
                    ),
                  ),
```

Also change the chat icon a few lines above (this is one of the plan's `Routes.chat` fix sites, handled here since this file is already open for the cancel/reschedule fix — Task 11 does not touch this file again):
```dart
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, Routes.chat),
```
to:
```dart
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'partner': pro.name}),
```

- [ ] **Step 2: Make `_confirmCancel` actually cancel**

Change the method signature and body:
```dart
  void _confirmCancel(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Cancel this booking?', style: SL.sora(16)),
        content: Text('Free cancellation applies up to 2 hours before the appointment.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep it', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
            },
            child: Text('Cancel booking', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
  }
```
to:
```dart
  void _confirmCancel(BuildContext context, Booking? booking) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Cancel this booking?', style: SL.sora(16)),
        content: Text('Free cancellation applies up to 2 hours before the appointment.',
            style: SL.manrope(13, color: SL.body, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep it', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () {
              if (booking != null) context.read<BookingController>().cancel(booking);
              Navigator.pop(ctx);
              slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
            },
            child: Text('Cancel booking', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
  }
```
(the call site from Step 1 already passes `booking`, which is the existing `final booking = context.watch<BookingController>().active;` local already in scope in `build()`).

- [ ] **Step 3: Manual verification**

Run: `cd mobile && flutter analyze` — expect the unchanged 2-issue baseline.
Manually: open a confirmed booking's detail screen, tap Cancel Booking → Cancel booking in the dialog, confirm the booking now shows as cancelled in My Bookings' Past tab (Task 8 makes this visible) instead of vanishing.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/screens/client/booking_detail_screen.dart
git commit -m "fix: wire client Cancel Booking to a real cancellation, remove no-op Reschedule"
```

---

### Task 8: Declined/cancelled bookings surface in the Past tab

**Files:**
- Modify: `mobile/lib/state/app_state.dart:225` (`BookingController.past` getter)
- Test: `mobile/test/state/booking_controller_test.dart`

**Interfaces:**
- Consumes: `BookingStatus.declined` (existing). The `_reviewedCard` badge fix this task originally called for was already written directly into `my_bookings_screen.dart` in Task 3, Step 1, so this task is now purely the getter fix + its test.

- [ ] **Step 1: Include declined bookings in `past`**

In `mobile/lib/state/app_state.dart:225`, change:
```dart
  List<Booking> get past => _bookings.where((b) => b.status == BookingStatus.past).toList();
```
to:
```dart
  List<Booking> get past =>
      _bookings.where((b) => b.status == BookingStatus.past || b.status == BookingStatus.declined).toList();
```

- [ ] **Step 2: Write the getter test**

Add to `mobile/test/state/booking_controller_test.dart`:
```dart

  test('BookingController.past includes cancelled bookings alongside completed ones', () {
    final controller = BookingController();
    final booking = controller.bookings.first;

    controller.cancel(booking);

    expect(controller.past, contains(booking));
  });
```

- [ ] **Step 3: Run the tests**

Run: `cd mobile && flutter test test/state/booking_controller_test.dart test/screens/client/my_bookings_screen_test.dart`
Expected: all PASS.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/test/state/booking_controller_test.dart
git commit -m "fix: surface cancelled bookings in Past instead of dropping them"
```

---

### Task 9: Worker job screens read real booking state

**Files:**
- Modify: `mobile/lib/screens/worker/worker_job_detail_screen.dart` (full rewrite to be argument-aware)
- Modify: `mobile/lib/screens/worker/worker_jobs_screen.dart` (`_bookingCard` passes arguments, Completed tab reads real bookings)
- Modify: `mobile/lib/screens/worker/worker_dashboard_screen.dart` ("Today's jobs")
- Modify: `mobile/lib/screens/worker/calendar_screen.dart` (scheduled-day detection)

**Interfaces:**
- Consumes: `BookingController.confirmed`/`.upcoming`/`.bookings` (existing), `BookingStatus.awaitingClientReview` (Task 1).
- Produces: `worker_job_detail_screen.dart` now reads `ModalRoute.of(context)?.settings.arguments as Booking?` and passes that booking on to `Routes.completeJob` — Task 10 depends on this. Its chat button also passes `arguments: {'partner': clientName}` directly (folded in here since this file is already a full rewrite — Task 11 does not touch it again).

- [ ] **Step 1: `WorkerJobDetailScreen` reads a `Booking` argument**

Replace the entire contents of `mobile/lib/screens/worker/worker_job_detail_screen.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// L — Worker · Job Detail. Reads the real Booking passed from
/// worker_jobs_screen.dart; falls back to placeholder content when opened
/// without one (e.g. from the dashboard's still-mock "Today's jobs" flavor card).
class WorkerJobDetailScreen extends StatelessWidget {
  const WorkerJobDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final b = args is Booking ? args : null;
    final clientName = b?.clientName ?? 'Jenna Torres';
    final clientInitials = b?.clientInitials ?? 'JT';
    final service = b?.service ?? 'Kitchen sink leak repair';
    final dateTime = b == null ? 'Tue May 26 · 9:00 AM' : '${b.dateLabel} · ${b.timeLabel}';
    final address = b?.address ?? '142 Market St';
    final description = b?.description ??
        'Leaky pipe under the kitchen sink — dripping constantly. Started yesterday. Needs fix before it warps the cabinet.';
    final payout = b == null ? r'$170 cash' : '\$${b.total.toStringAsFixed(0)} cash';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Job details',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration:
                          const BoxDecoration(color: SL.greenDot, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text('Confirmed',
                        style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  SLCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SLAvatar(clientInitials, gradient: SL.avatarOrange, size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(clientName,
                                  style: SL.manrope(14.5, weight: FontWeight.w800)),
                              Text.rich(
                                TextSpan(children: [
                                  const TextSpan(text: 'Client · '),
                                  const WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: Icon(Icons.star_rounded,
                                        size: 11, color: SL.gold),
                                  ),
                                  const TextSpan(text: ' 5.0 rating'),
                                ]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SL.manrope(12, color: SL.muted),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, Routes.chat,
                              arguments: {'partner': clientName}),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              border: Border.all(color: SL.teal, width: 1.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.chat_bubble_outline_rounded,
                                size: 17, color: SL.teal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            border: Border.all(color: SL.border, width: 1.4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.call_outlined, size: 17, color: SL.label),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLMapPlaceholder(
                    height: 120,
                    child: Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: SL.teal,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: SL.ctaShadow,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.near_me_outlined, size: 12, color: Colors.white),
                            const SizedBox(width: 5),
                            Text('Get Directions',
                                style: SL.manrope(11, weight: FontWeight.w700, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SLKeyValueRow('Service', service),
                        SLKeyValueRow('Date & time', dateTime),
                        SLKeyValueRow('Address', address),
                        SLKeyValueRow('Your earnings', payout,
                            valueColor: SL.green, divider: false),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SLSectionLabel("Client's description"),
                        const SizedBox(height: 7),
                        Text(
                          description,
                          style: SL.manrope(13, color: SL.body, height: 1.55),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton('Complete Job & Log Earnings →',
                      onTap: () => Navigator.pushNamed(context, Routes.completeJob, arguments: b)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```
(the "Address" key-value row previously read a hardcoded date string and had no address row at all — this version adds a real Address row since `Booking.address` already exists and was simply unused; the map's "Get Directions" pill stays decorative, matching this app's existing convention of a non-functional map placeholder elsewhere).

- [ ] **Step 2: `worker_jobs_screen.dart`'s confirmed-booking cards pass their real `Booking`**

In `mobile/lib/screens/worker/worker_jobs_screen.dart`'s `_bookingCard`, change:
```dart
      onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail),
```
to:
```dart
      onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail, arguments: b),
```
(`_upcomingCard`, which renders `MockData.upcomingJobs` flavor tuples with no corresponding real `Booking`, is left passing no arguments — `WorkerJobDetailScreen`'s Step 1 fallback already handles that case correctly).

- [ ] **Step 3: Completed tab reads real bookings instead of the mock table**

Replace `_completedList()`:
```dart
  Widget _completedList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Completed · 24 total',
            style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.muted)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: SL.cardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < MockData.completedJobs.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  decoration: BoxDecoration(
                    border: i == MockData.completedJobs.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: SL.divider)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(MockData.completedJobs[i].$1,
                                style: SL.manrope(13.5, weight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(MockData.completedJobs[i].$2,
                                style: SL.manrope(11.5, color: SL.hint)),
                          ],
                        ),
                      ),
                      Text(MockData.completedJobs[i].$3,
                          style: SL.sora(14, weight: FontWeight.w800, color: SL.green)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
```
with:
```dart
  Widget _completedList(List<Booking> completed) {
    if (completed.isEmpty) {
      return const SLEmptyState(
        icon: Icons.task_alt_outlined,
        title: 'No completed jobs yet',
        subtitle: "Jobs you mark complete will show up here, including ones still awaiting the client's review.",
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Completed · ${completed.length} total',
            style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.muted)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: SL.cardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < completed.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  decoration: BoxDecoration(
                    border: i == completed.length - 1
                        ? null
                        : const Border(bottom: BorderSide(color: SL.divider)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${completed[i].service} · ${completed[i].clientName}',
                                style: SL.manrope(13.5, weight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(
                                completed[i].status == BookingStatus.awaitingClientReview
                                    ? 'Awaiting client review'
                                    : completed[i].dateLabel,
                                style: SL.manrope(11.5, color: SL.hint)),
                          ],
                        ),
                      ),
                      Text('+\$${(completed[i].cashReceived ?? completed[i].total).toStringAsFixed(0)}',
                          style: SL.sora(14, weight: FontWeight.w800, color: SL.green)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
```
and update its call site:
```dart
                      1 => _pendingItems(context, requests),
                      2 => [_completedList()],
```
to:
```dart
                      1 => _pendingItems(context, requests),
                      2 => [_completedList(controller.bookings
                          .where((b) =>
                              b.status == BookingStatus.past ||
                              b.status == BookingStatus.awaitingClientReview)
                          .toList())],
```

- [ ] **Step 4: Dashboard "Today's jobs" reads real confirmed bookings**

In `mobile/lib/screens/worker/worker_dashboard_screen.dart`, add `final confirmed = context.watch<BookingController>().confirmed;` alongside the existing `requestCount` line, then replace:
```dart
                      SLSectionHeader('Today\'s jobs',
                          size: 16,
                          actionLabel: 'View all',
                          onAction: () => Navigator.pushNamed(context, Routes.workerJobs)),
                      const SizedBox(height: 11),
                      _jobCard(context,
                          time: '9:00 AM',
                          confirmed: true,
                          title: 'Kitchen sink repair · Jenna Torres',
                          meta: '142 Market St · ',
                          amount: r'$75 + $95',
                          onTap: () =>
                              Navigator.pushNamed(context, Routes.workerJobDetail)),
                      const SizedBox(height: 10),
                      _jobCard(context,
                          time: '2:00 PM',
                          confirmed: false,
                          title: 'Bathroom faucet · Robert Kim',
                          meta: '88 Pine Ave · ',
                          amount: r'$75'),
```
with:
```dart
                      SLSectionHeader('Today\'s jobs',
                          size: 16,
                          actionLabel: 'View all',
                          onAction: () => Navigator.pushNamed(context, Routes.workerJobs)),
                      const SizedBox(height: 11),
                      if (confirmed.isEmpty)
                        SLCard(
                          child: Text('No confirmed jobs yet — accepted bookings will show up here.',
                              style: SL.manrope(12.5, color: SL.hint)),
                        )
                      else
                        for (var i = 0; i < confirmed.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _jobCard(context,
                              time: confirmed[i].timeLabel,
                              confirmed: true,
                              title: '${confirmed[i].service} · ${confirmed[i].clientName}',
                              meta: '${confirmed[i].address} · ',
                              amount: '\$${confirmed[i].total.toStringAsFixed(0)}',
                              onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail,
                                  arguments: confirmed[i])),
                        ],
```
(this reads all confirmed bookings, not a same-day subset — `Booking` has no real `DateTime` field, only a display string, so a true "today" filter isn't honestly derivable here, matching how `worker_jobs_screen.dart`'s own "Upcoming" tab already just uses `controller.confirmed` unfiltered by date).

- [ ] **Step 5: Calendar marks real scheduled days**

In `mobile/lib/screens/worker/calendar_screen.dart`, add `import 'package:provider/provider.dart';` and `import '../../models/models.dart';`. Change `_days` from a hardcoded-boolean tuple list to a weekday/day-number-only list:
```dart
  static const _days = [
    ('Mon', '25'),
    ('Tue', '26'),
    ('Wed', '27'),
    ('Thu', '28'),
    ('Fri', '29'),
    ('Sat', '30'),
    ('Sun', '31'),
  ];
```
Add a helper method:
```dart
  bool _hasJobOn(List<Booking> bookings, String weekday, String day) =>
      bookings.any((b) => b.dateLabel.contains(weekday) && b.dateLabel.contains(day));
```
In `build()`, read `final upcoming = context.watch<BookingController>().upcoming;` and change the day-strip rendering:
```dart
                  Row(
                    children: [
                      for (var i = 0; i < _days.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? SL.teal : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? null : Border.all(color: SL.border),
                            ),
                            child: Column(
                              children: [
                                Text(_days[i].$1,
                                    style: SL.manrope(9.5,
                                        weight: FontWeight.w700,
                                        color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2)
                                            ? Colors.white.withValues(alpha: .8)
                                            : SL.hint)),
                                const SizedBox(height: 2),
                                Text(_days[i].$2,
                                    style: SL.sora(14,
                                        color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? Colors.white : SL.ink)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
```
(`upcoming` includes `pending`/`proposed`/`confirmed` — a superset of `confirmed` alone, so a day with any of those states shows as scheduled, which is more useful on a calendar than only strictly-confirmed days).

- [ ] **Step 6: Verify**

Run: `cd mobile && flutter analyze` — expect the unchanged 2-issue baseline.
Run: `cd mobile && flutter test`
Expected: full suite passes.

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/screens/worker/worker_job_detail_screen.dart mobile/lib/screens/worker/worker_jobs_screen.dart mobile/lib/screens/worker/worker_dashboard_screen.dart mobile/lib/screens/worker/calendar_screen.dart
git commit -m "fix: worker job/dashboard/calendar screens read real booking state"
```

---

### Task 10: Completion & review flow wiring

**Files:**
- Modify: `mobile/lib/screens/worker/complete_job_screen.dart`
- Modify: `mobile/lib/screens/client/review_screen.dart`

**Interfaces:**
- Consumes: `BookingController.workerComplete` (Task 1), `BookingStatus.awaitingClientReview` (Task 1). The client's Complete & Review prompt gating was already written into `my_bookings_screen.dart` in Task 3, Step 1, and `worker_job_detail_screen.dart` already passes its `Booking` to `Routes.completeJob` (Task 9, Step 1) — this task only needs to make `CompleteJobScreen` itself read that argument and persist it, and gate `review_screen.dart`'s finalize call.

- [ ] **Step 1: `CompleteJobScreen` reads the booking and persists via `workerComplete`**

In `mobile/lib/screens/worker/complete_job_screen.dart`, add imports:
```dart
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
```
Add fields and a `didChangeDependencies` override:
```dart
  bool _initialized = false;
  Booking? _booking;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Booking) _booking = args;
      _initialized = true;
    }
  }
```
Change `_complete()`:
```dart
  void _complete() {
    if (!_cashReceived) {
      slSnack(context, 'Confirm you received cash first', icon: Icons.info_outline);
      return;
    }
    if (_stars == 0) {
      slSnack(context, 'Please rate your client', icon: Icons.star_border_rounded);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.earnings);
  }
```
to:
```dart
  void _complete() {
    if (!_cashReceived) {
      slSnack(context, 'Confirm you received cash first', icon: Icons.info_outline);
      return;
    }
    if (_stars == 0) {
      slSnack(context, 'Please rate your client', icon: Icons.star_border_rounded);
      return;
    }
    FocusScope.of(context).unfocus();
    final booking = _booking;
    if (booking != null) {
      context.read<BookingController>().workerComplete(
            booking,
            cashReceived: _total.toDouble(),
            rating: _stars,
            note: _note.text.trim(),
          );
    }
    Navigator.pushNamed(context, Routes.earnings);
  }
```
Update `build()` to show the real client when available — change:
```dart
            const SLHeader(title: 'Complete job', subtitle: 'Kitchen sink repair · Jenna Torres'),
```
to:
```dart
            SLHeader(
                title: 'Complete job',
                subtitle:
                    '${_booking?.service ?? 'Kitchen sink repair'} · ${_booking?.clientName ?? 'Jenna Torres'}'),
```
and change the "Rate your client" card's hardcoded avatar/name:
```dart
                        Row(
                          children: [
                            const SLAvatar('JT', gradient: SL.avatarOrange, size: 40),
                            const SizedBox(width: 11),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Jenna Torres', style: SL.manrope(13.5, weight: FontWeight.w800)),
                                Text('Client · 5.0 avg', style: SL.manrope(11.5, color: SL.hint)),
                              ],
                            ),
                          ],
                        ),
```
to:
```dart
                        Row(
                          children: [
                            SLAvatar(_booking?.clientInitials ?? 'JT', gradient: SL.avatarOrange, size: 40),
                            const SizedBox(width: 11),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_booking?.clientName ?? 'Jenna Torres',
                                    style: SL.manrope(13.5, weight: FontWeight.w800)),
                                Text('Client · 5.0 avg', style: SL.manrope(11.5, color: SL.hint)),
                              ],
                            ),
                          ],
                        ),
```

- [ ] **Step 2: `review_screen.dart` only finalizes an `awaitingClientReview` booking**

In `mobile/lib/screens/client/review_screen.dart`, add `import '../../models/models.dart';`. In `_submit()`, change:
```dart
    final controller = context.read<BookingController>();
    final booking = controller.active;
    if (booking != null) controller.completeAndReview(booking);
```
to:
```dart
    final controller = context.read<BookingController>();
    final booking = controller.active;
    if (booking != null && booking.status == BookingStatus.awaitingClientReview) {
      controller.completeAndReview(booking);
    }
```

- [ ] **Step 3: Manual end-to-end verification**

Run: `cd mobile && flutter analyze` — expect the unchanged 2-issue baseline.
Manually: as a worker, accept a booking, open its job detail, tap "Complete Job & Log Earnings", confirm cash + rate the client + submit — confirm it moves to the worker's Completed tab labeled "Awaiting client review" (Task 9, Step 3). Switch to the client role, open My Bookings, confirm the "✓ Complete & Review" prompt now appears (it must NOT have appeared while the booking was merely `confirmed`), submit a review, confirm the booking now shows as "Completed & reviewed" in Past.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/screens/worker/complete_job_screen.dart mobile/lib/screens/client/review_screen.dart
git commit -m "feat: wire worker-complete -> awaitingClientReview -> client-review flow"
```

---

### Task 11: Chat partner threading across the remaining entry points

**Files:**
- Modify: `mobile/lib/screens/client/chat_screen.dart`
- Modify: `mobile/lib/screens/client/booking_confirmed_screen.dart:142`
- Modify: `mobile/lib/screens/worker/incoming_request_screen.dart:235`
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart:785`
- Modify: `mobile/lib/screens/client/job_offers_screen.dart:220`
- Modify: `mobile/lib/screens/client/messages_screen.dart:216`
- Test: `mobile/test/state/chat_controller_test.dart`, `mobile/test/screens/client/chat_screen_test.dart` (new)

**Interfaces:**
- Consumes: `ChatController.open(String partner)` (already exists, `app_state.dart:537-540`).

Note on what's already done: `pro_profile_screen.dart`'s chat button (Task 5, Step 2), `booking_detail_screen.dart`'s (Task 7, Step 1), `worker_job_detail_screen.dart`'s (Task 9, Step 1), and `my_bookings_screen.dart`'s two occurrences (Task 3, Step 1) already pass `arguments: {'partner': ...}`. `explore_screen.dart`'s two former call sites were deleted in Task 4 along with the duplicate `_upcomingCard`. This task covers the remaining 6 call sites plus `ChatScreen` itself.

- [ ] **Step 1: `ChatScreen` reads the partner argument**

In `mobile/lib/screens/client/chat_screen.dart`, remove the hardcoded constant:
```dart
  static const _threadKey = 'Marcus Johnson';
```
Replace it with a mutable field and argument-reading, keeping every other method's existing `_threadKey` references working unchanged:
```dart
  bool _initialized = false;
  String _threadKey = 'Marcus Johnson';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['partner'] is String) {
        _threadKey = args['partner'] as String;
      } else {
        _threadKey = context.read<SessionState>().isPro ? 'Jenna Torres' : 'Marcus Johnson';
      }
      _initialized = true;
    }
  }
```
In `build()`, derive the header's display name/initials from `_threadKey` instead of the old role-only logic:
```dart
  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final items = context.watch<ChatController>().thread(_threadKey);
    final partnerName = _threadKey;
    final parts = partnerName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final partnerInitials = parts.isEmpty
        ? 'U'
        : (parts.length == 1 ? parts.first.substring(0, 1) : parts.first.substring(0, 1) + parts.last.substring(0, 1))
            .toUpperCase();
    final partnerGradient = isPro ? SL.avatarOrange : SL.avatarTeal;
    final partnerFirst = partnerName.split(' ').first;
```
(every other method — `_send`, `_accept`, `_sendPhoto`, `_composeQuote`, `_composeAppointment` — already reads the instance field `_threadKey` and needs no further change).

- [ ] **Step 2: Fix the 6 remaining call sites**

`booking_confirmed_screen.dart:142` — change:
```dart
              SLOutlineButton('Message $firstName',
                  onTap: () => Navigator.pushNamed(context, Routes.chat)),
```
to:
```dart
              SLOutlineButton('Message $firstName',
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': pro.name})),
```

`incoming_request_screen.dart:235` — change:
```dart
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat),
                  child: Text('message client first',
```
to:
```dart
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': b.clientName}),
                  child: Text('message client first',
```

`services_pricing_screen.dart:785` (inside `_bookingRequestCard(Booking booking)`) — change:
```dart
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, Routes.chat),
                child: Container(
```
to:
```dart
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, Routes.chat,
                    arguments: {'partner': booking.clientName}),
                child: Container(
```

`job_offers_screen.dart:220` (inside `_OfferCard`) — change:
```dart
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat),
                  child: Container(
```
to:
```dart
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'partner': offer.name}),
                  child: Container(
```

`messages_screen.dart:216` (inside `_ThreadRow`) — change:
```dart
      onTap: () => Navigator.pushNamed(context, Routes.chat),
```
to:
```dart
      onTap: () => Navigator.pushNamed(context, Routes.chat, arguments: {'partner': thread.name}),
```

- [ ] **Step 3: Write the ChatController/ChatScreen argument tests**

Add to `mobile/test/state/chat_controller_test.dart`:
```dart

  test('ChatController thread for a never-opened partner starts empty, not an error', () {
    final chat = ChatController();
    final thread = chat.thread('Someone New');
    expect(thread, isEmpty);
  });
```

Create `mobile/test/screens/client/chat_screen_test.dart`:
```dart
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
```

- [ ] **Step 4: Run the tests**

Run: `cd mobile && flutter test test/state/chat_controller_test.dart test/screens/client/chat_screen_test.dart`
Expected: all PASS.

Run: `cd mobile && flutter analyze` — expect the unchanged 2-issue baseline.

- [ ] **Step 5: Manual end-to-end verification**

Run: `flutter run`. Open chat from at least 3-4 different entry points (pro profile, messages inbox, incoming request, job offers) and confirm each shows the correct partner name in the header (and an empty thread for anyone other than "Marcus Johnson", which is expected mock-data behavior per the spec).

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/screens/client/chat_screen.dart mobile/lib/screens/client/booking_confirmed_screen.dart mobile/lib/screens/worker/incoming_request_screen.dart mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/client/job_offers_screen.dart mobile/lib/screens/client/messages_screen.dart mobile/test/state/chat_controller_test.dart mobile/test/screens/client/chat_screen_test.dart
git commit -m "feat: thread the real chat partner through the remaining entry points"
```

---

## Self-Review

**Spec coverage:**
- Section A (discovery consolidation) → Tasks 3, 4, 5. ✅
- Section B (gig lifecycle: persistence, photos, honest analytics/reviews) → Tasks 2, 6. ✅
- Section C (booking lifecycle: cancel/reschedule, declined-in-Past, worker screens) → Tasks 3 (badge), 7, 8, 9. ✅
- Section D (completion & reviews: new status, controller method, gating, scoped reviews) → Tasks 1, 3 (gating), 5 (reviews scoping), 9 (worker completed tab), 10. ✅
- Section E (chat context) → Tasks 3, 5, 7, 9, 11 (fixes distributed to whichever task already had the file open, per each task's "Interfaces"/note callouts — all ~12 sites are accounted for exactly once). ✅
- Section F (profile honesty / verification badges) → Task 5. ✅
- Testing section → controller tests (Task 1, 8), widget tests (Task 3, 11), manual end-to-end passes called out in Tasks 6, 7, 10, 11.
- Out-of-scope items (backend integration, job-posts path, screen renaming, shared card widget, per-worker VerificationController) → untouched by every task above.

**Placeholder scan:** no `TBD`/`TODO`/"add appropriate handling"-style steps; every step shows exact before/after code or exact new file content.

**Type consistency:** `BookingController.cancel(Booking b)` (Task 1) called identically in Task 7; `BookingController.workerComplete(Booking b, {required double cashReceived, required int rating, required String note})` (Task 1) called with the same named parameters in Task 10; `MyBookingsList({required BookingTab tab})` (Task 3) constructed identically in Task 4; `showGigDetailSheet(BuildContext, ServiceGig)` (Task 4) called identically in Task 5; `Review.workerName` (Task 2) read identically in Tasks 5 and 6; `ServiceGig.photos` (Task 2) read/written identically in Task 6. Task 3's rewrite of `my_bookings_screen.dart` already contains the exact code Tasks 8/10/11 describe touching there — cross-checked so no task references a line that a prior task already changed differently.

---

## Execution Handoff

Plan complete and saved to `docs/superpowers/plans/2026-07-30-gig-marketplace-connections.md`. Two execution options:

**1. Subagent-Driven (recommended)** - I dispatch a fresh subagent per task, review between tasks, fast iteration

**2. Inline Execution** - Execute tasks in this session using executing-plans, batch execution with checkpoints

Which approach?
