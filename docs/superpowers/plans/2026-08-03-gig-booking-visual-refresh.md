# Gig & Booking Screens Visual Refresh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring client Explore Gigs / My Bookings and worker My Gigs / Bookings up to a modern, "alive" mobile-marketplace standard (photo-hero gig cards, a booking status stepper, staggered entrance animation, swipe actions, skeleton loading, haptics) while staying inside the existing `SL.*` "Teal Canvas" design system — and fix a real persistence regression in `create_gig_screen.dart` found during investigation.

**Architecture:** Two new shared widgets (`SLStatusStepper`, `SLGigPhotoCard`) in `mobile/lib/widgets/`, built once and reused across the four target screens, which are then individually retrofitted to use them. A small motion-duration helper (`slMotion`) makes every new animation reduced-motion-safe. One Dart model field (`Booking.scheduledAt`) is added to support deriving the stepper's "In Progress" stage client-side, since the backend has no such status. No backend, API, or Prisma changes anywhere in this plan.

**Tech Stack:** Flutter 3.9+, `provider` (state), `http` via the existing `ApiClient`/`GigService`/`BookingService` (networking — untouched), `flutter_animate` (new — declarative animations), `cached_network_image` (new — gig photo loading/caching), `flutter_slidable` (new — swipe actions), `confetti` (new, optional — completion celebration).

## Global Constraints

- Light mode only, `SL.*` tokens only (`mobile/lib/theme.dart`) — no new hex color literals, no dark-mode variant.
- No changes to booking/gig business logic, API contracts, or the Prisma schema (`backend/`) anywhere in this plan.
- `flutter analyze` (run from `mobile/`) must report **0 issues** after every task. `flutter test` (run from `mobile/`) must stay green — currently 55 passing across 15 files under `mobile/test/`.
- Every new looping/entrance animation's duration must be routed through the `slMotion(context, duration)` helper added in Task 3, so reduced-motion users (`MediaQuery.of(context).disableAnimations`) get an instant result instead of a forced animation.
- Package name for imports in this codebase is `servlocal` (e.g. `package:servlocal/models/models.dart`), not the directory name `mobile`.

---

### Task 1: Add motion & media dependencies

**Files:**
- Modify: `mobile/pubspec.yaml`

**Interfaces:**
- Produces: `flutter_animate`, `cached_network_image`, `flutter_slidable`, `confetti` available as imports for every later task.

- [ ] **Step 1: Add the four packages**

Run from `mobile/`:

```bash
flutter pub add flutter_animate cached_network_image flutter_slidable confetti
```

Expected: `pubspec.yaml` gains four new lines under `dependencies:`, and `pubspec.lock` is regenerated. `flutter pub add` runs `pub get` itself — no separate `flutter pub get` needed.

- [ ] **Step 2: Verify nothing broke**

```bash
flutter analyze
```

Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add mobile/pubspec.yaml mobile/pubspec.lock
git commit -m "chore(mobile): add flutter_animate, cached_network_image, flutter_slidable, confetti"
```

---

### Task 2: Add `Booking.scheduledAt` for stepper "In Progress" derivation

**Files:**
- Modify: `mobile/lib/models/models.dart:122-251` (the `Booking` class)
- Test: `mobile/test/models_test.dart` (new file)

**Interfaces:**
- Produces: `Booking.scheduledAt` — `final DateTime?`, populated by `Booking.fromJson` from the payload's `scheduledAt` field, `null` when absent/unparseable or when constructed via the plain constructor without it. Consumed by Task 3's `bookingStepperStage`.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/models_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/theme.dart';

void main() {
  group('Booking.fromJson', () {
    test('parses scheduledAt into a real DateTime', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'scheduledAt': '2026-08-10T14:00:00.000Z',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
        'finalAmount': '95',
      });

      expect(booking.scheduledAt, isNotNull);
      expect(booking.scheduledAt!.year, 2026);
      expect(booking.scheduledAt!.month, 8);
      expect(booking.scheduledAt!.day, 10);
    });

    test('leaves scheduledAt null when the payload has no scheduledAt', () {
      final booking = Booking.fromJson({
        'id': 'abc123',
        'status': 'ACCEPTED',
        'description': 'Kitchen deep clean',
        'address': '142 Market St',
      });

      expect(booking.scheduledAt, isNull);
    });
  });

  test('the plain Booking constructor defaults scheduledAt to null', () {
    final booking = Booking(
      ref: 'BK-#ABC123',
      pro: Pro(
        id: 'pro-1',
        name: 'Marcus Johnson',
        initials: 'MJ',
        gradient: SL.avatarTeal,
        trade: 'Plumbing',
        rating: '4.9',
        reviews: '12 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: r'$95',
        bio: 'Licensed Master Plumber',
      ),
      service: 'Kitchen Deep Clean',
      dateLabel: '8/10/2026',
      timeLabel: '2:00 PM',
      address: '142 Market St',
      total: 95,
    );

    expect(booking.scheduledAt, isNull);
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

```bash
flutter test test/models_test.dart
```

Expected: FAIL — `The named parameter 'scheduledAt' isn't defined` (the constructor doesn't accept it yet) or `booking.scheduledAt` doesn't exist.

- [ ] **Step 3: Add the field**

In `mobile/lib/models/models.dart`, in the main `Booking(...)` constructor (currently lines 123-139), add an optional named parameter:

```dart
class Booking {
  Booking({
    this.id = '',
    required this.ref,
    required this.pro,
    required this.service,
    required this.dateLabel,
    required this.timeLabel,
    required this.address,
    required dynamic total,
    this.status = BookingStatus.confirmed,
    this.description = '',
    this.clientName = 'Client',
    this.clientInitials = 'C',
    this.cashReceived,
    this.scheduledAt, // NEW
  }) : total = total is String
            ? (total.startsWith(r'$') ? total : '\$$total')
            : '\$${(total as num).toStringAsFixed(0)}';
```

Add the field itself alongside the other mutable fields (currently lines 238-248):

```dart
  final DateTime? scheduledAt; // NEW — when the appointment is scheduled for; null if unknown
```

- [ ] **Step 4: Populate it in `fromJson`**

In `Booking.fromJson` (currently lines 152-163), replace:

```dart
    DateTime scheduledDate = DateTime.now();
    if (json['scheduledAt'] is String) {
      try {
        scheduledDate = DateTime.parse(json['scheduledAt'] as String).toLocal();
      } catch (_) {}
    }

    final dateStr = '${scheduledDate.month}/${scheduledDate.day}/${scheduledDate.year}';
```

with:

```dart
    DateTime? parsedScheduledAt;
    if (json['scheduledAt'] is String) {
      try {
        parsedScheduledAt = DateTime.parse(json['scheduledAt'] as String).toLocal();
      } catch (_) {}
    }
    final scheduledDate = parsedScheduledAt ?? DateTime.now();

    final dateStr = '${scheduledDate.month}/${scheduledDate.day}/${scheduledDate.year}';
```

Then, in the `Booking(...)` construction inside `fromJson` (currently lines 195-222), add `scheduledAt: parsedScheduledAt,` alongside the other named arguments (e.g. right after `cashReceived: ...,`).

- [ ] **Step 5: Run the tests to verify they pass**

```bash
flutter test test/models_test.dart
```

Expected: PASS (3 tests).

- [ ] **Step 6: Run the full suite and analyze**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, `All tests passed!` (58 — the 55 existing plus these 3 new).

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/models/models.dart mobile/test/models_test.dart
git commit -m "feat(mobile): add Booking.scheduledAt for client-side in-progress derivation"
```

---

### Task 3: `SLStatusStepper` widget + stage-derivation helper + reduced-motion helper

**Files:**
- Create: `mobile/lib/widgets/motion.dart`
- Create: `mobile/lib/widgets/status_stepper.dart`
- Test: `mobile/test/widgets/status_stepper_test.dart`

**Interfaces:**
- Produces: `Duration slMotion(BuildContext context, Duration base)` in `widgets/motion.dart` — consumed by every later animation.
- Produces: `SLStatusStepper({required int currentStage})` (0-3) and top-level `int? bookingStepperStage(Booking b)` in `widgets/status_stepper.dart` — consumed by Tasks 7 and 9.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/widgets/status_stepper_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

Booking _booking({required BookingStatus status, DateTime? scheduledAt}) => Booking(
      ref: 'BK-#TEST01',
      pro: Pro(
        id: 'pro-1',
        name: 'Marcus Johnson',
        initials: 'MJ',
        gradient: SL.avatarTeal,
        trade: 'Plumbing',
        rating: '4.9',
        reviews: '12 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: r'$95',
        bio: 'Licensed Master Plumber',
      ),
      service: 'Kitchen Deep Clean',
      dateLabel: '8/10/2026',
      timeLabel: '2:00 PM',
      address: '142 Market St',
      total: 95,
      status: status,
      scheduledAt: scheduledAt,
    );

void main() {
  group('bookingStepperStage', () {
    test('pending maps to stage 0', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.pending)), 0);
    });

    test('proposed maps to stage 1', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.proposed)), 1);
    });

    test('confirmed with a future scheduledAt maps to stage 1', () {
      final future = DateTime.now().add(const Duration(days: 1));
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed, scheduledAt: future)), 1);
    });

    test('confirmed with a past scheduledAt maps to stage 2 (in progress)', () {
      final past = DateTime.now().subtract(const Duration(hours: 1));
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed, scheduledAt: past)), 2);
    });

    test('confirmed with no scheduledAt falls back to stage 1', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.confirmed)), 1);
    });

    test('awaitingClientReview maps to stage 3', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.awaitingClientReview)), 3);
    });

    test('past (genuinely completed) maps to stage 3', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.past)), 3);
    });

    test('declined (covers both declined requests and cancelled bookings) returns null', () {
      expect(bookingStepperStage(_booking(status: BookingStatus.declined)), isNull);
    });
  });

  testWidgets('SLStatusStepper renders all 4 stage labels', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SLStatusStepper(currentStage: 1))),
    );

    expect(find.text('Requested'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/widgets/status_stepper_test.dart
```

Expected: FAIL — `Target of URI doesn't exist: 'package:servlocal/widgets/status_stepper.dart'`.

- [ ] **Step 3: Create the motion helper**

Create `mobile/lib/widgets/motion.dart`:

```dart
import 'package:flutter/material.dart';

/// Returns [base] normally, or [Duration.zero] when the user has requested
/// reduced motion (an OS-level accessibility setting Flutter surfaces via
/// MediaQuery). Every new `.animate(...)` call added by the visual-refresh
/// work should route its duration through this, so reduced-motion users get
/// an instant result instead of a forced animation.
Duration slMotion(BuildContext context, Duration base) =>
    MediaQuery.of(context).disableAnimations ? Duration.zero : base;
```

- [ ] **Step 4: Implement `SLStatusStepper` and `bookingStepperStage`**

Create `mobile/lib/widgets/status_stepper.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/models.dart';
import '../theme.dart';
import 'motion.dart';

/// Horizontal 4-stage booking-lifecycle tracker: Requested / Confirmed /
/// In Progress / Done. Only meaningful for bookings on the normal happy
/// path — see [bookingStepperStage], which returns null for a declined or
/// cancelled booking; callers must skip rendering this widget in that case.
class SLStatusStepper extends StatelessWidget {
  const SLStatusStepper({super.key, required this.currentStage});

  /// 0 = Requested, 1 = Confirmed, 2 = In Progress, 3 = Done.
  final int currentStage;

  static const _labels = ['Requested', 'Confirmed', 'In Progress', 'Done'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              _dot(context, i),
              if (i < 3) _line(i < currentStage),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Text(
                  _labels[i],
                  textAlign: i == 0 ? TextAlign.left : (i == 3 ? TextAlign.right : TextAlign.center),
                  style: SL.manrope(9.5, color: SL.hint),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _dot(BuildContext context, int i) {
    final done = i < currentStage;
    final active = i == currentStage;
    final dot = Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (done || active) ? SL.teal : SL.border,
      ),
    );
    if (!active) return dot;
    return dot
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(begin: 1, end: 1.6, duration: slMotion(context, 700.ms), curve: Curves.easeInOut)
        .fadeOut(begin: 1, end: .35, duration: slMotion(context, 700.ms));
  }

  Widget _line(bool done) => Expanded(
        child: Container(height: 2, color: done ? SL.teal : SL.border),
      );
}

/// Maps a [Booking] to a stepper stage (0-3), or null if this booking
/// shouldn't show a stepper at all. Declined covers both a worker's declined
/// request and a cancelled booking (BookingController.pastBookings merges
/// BookingStatus.past and BookingStatus.declined into one "Past" list — see
/// mobile/lib/state/app_state.dart:244-246 — so declined is the signal for
/// "don't show progress, this didn't complete normally").
int? bookingStepperStage(Booking b) {
  switch (b.status) {
    case BookingStatus.declined:
      return null;
    case BookingStatus.pending:
      return 0;
    case BookingStatus.proposed:
      return 1;
    case BookingStatus.confirmed:
      if (b.scheduledAt != null && b.scheduledAt!.isBefore(DateTime.now())) {
        return 2;
      }
      return 1;
    case BookingStatus.awaitingClientReview:
    case BookingStatus.past:
      return 3;
  }
}
```

- [ ] **Step 5: Run to verify it passes**

```bash
flutter test test/widgets/status_stepper_test.dart
```

Expected: PASS (9 tests).

- [ ] **Step 6: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing (67 — 58 plus these 9).

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/widgets/motion.dart mobile/lib/widgets/status_stepper.dart mobile/test/widgets/status_stepper_test.dart
git commit -m "feat(mobile): add SLStatusStepper widget and reduced-motion helper"
```

---

### Task 4: `SLGigPhotoCard` widget + tests

**Files:**
- Create: `mobile/lib/widgets/gig_photo_card.dart`
- Test: `mobile/test/widgets/gig_photo_card_test.dart`

**Interfaces:**
- Consumes: `slMotion` from `widgets/motion.dart` (Task 3).
- Produces: `SLGigPhotoCard({required categoryLabel, required title, required footer, photoUrl, trailingPhotoControl, infoRow, descriptionText, onTitleTap, animationIndex})` — consumed by Tasks 6 and 8. `photoUrl` is nullable and falls back to the existing `SLPhotoPlaceholder` — for a gig with no photo (e.g. one created before photos were mandatory). Callers own `infoRow`, `descriptionText`, and `footer` content since Explore Gigs and My Gigs show different information there; this widget only owns the shared photo/title/motion chrome.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/widgets/gig_photo_card_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/widgets/gig_photo_card.dart';

void main() {
  testWidgets('SLGigPhotoCard shows a placeholder when photoUrl is null', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SLGigPhotoCard(
          categoryLabel: 'Plumbing',
          title: 'Emergency Pipe Leak & Burst Repair',
          footer: Text('Book Now'),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400)); // let the entrance animation settle

    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Emergency Pipe Leak & Burst Repair'), findsOneWidget);
    expect(find.text('Book Now'), findsOneWidget);
  });

  testWidgets('SLGigPhotoCard renders the trailing photo control and info row when provided', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SLGigPhotoCard(
          categoryLabel: 'Cleaning',
          title: 'Kitchen Deep Clean',
          footer: Text('View Details'),
          trailingPhotoControl: Icon(Icons.favorite_border),
          infoRow: Text('Marcus Johnson · 4.9'),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.text('Marcus Johnson · 4.9'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/widgets/gig_photo_card_test.dart
```

Expected: FAIL — `Target of URI doesn't exist: 'package:servlocal/widgets/gig_photo_card.dart'`.

- [ ] **Step 3: Implement `SLGigPhotoCard`**

Create `mobile/lib/widgets/gig_photo_card.dart`:

```dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme.dart';
import 'common.dart';
import 'motion.dart';

/// Photo-hero card shared by gig-browsing (client Explore Gigs) and
/// gig-management (worker My Gigs) lists. Callers own the info row,
/// description, and footer content since the two screens' actions differ;
/// this widget only owns the shared photo/title/motion chrome.
class SLGigPhotoCard extends StatelessWidget {
  const SLGigPhotoCard({
    super.key,
    required this.categoryLabel,
    required this.title,
    required this.footer,
    this.photoUrl,
    this.trailingPhotoControl,
    this.infoRow,
    this.descriptionText,
    this.onTitleTap,
    this.animationIndex = 0,
  });

  final String categoryLabel;
  final String title;
  final Widget footer;
  final String? photoUrl;
  final Widget? trailingPhotoControl;
  final Widget? infoRow;
  final String? descriptionText;
  final VoidCallback? onTitleTap;

  /// Position of this card in its list — staggers the entrance animation so
  /// cards rise in one after another instead of all at once.
  final int animationIndex;

  @override
  Widget build(BuildContext context) {
    final card = SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                _photo(),
                Positioned(
                  top: 9,
                  left: 9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .92),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(categoryLabel,
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDark)),
                  ),
                ),
                if (trailingPhotoControl != null)
                  Positioned(top: 9, right: 9, child: trailingPhotoControl!),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: onTitleTap,
            child: Text(title, style: SL.sora(15.5, weight: FontWeight.w800, color: SL.ink)),
          ),
          if (descriptionText != null && descriptionText!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(descriptionText!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SL.manrope(12.5, color: SL.body, height: 1.45)),
          ],
          if (infoRow != null) ...[const SizedBox(height: 12), infoRow!],
          const SizedBox(height: 14),
          const Divider(height: 1, color: SL.divider),
          const SizedBox(height: 12),
          footer,
        ],
      ),
    );

    return card
        .animate(delay: slMotion(context, (animationIndex * 90).ms))
        .fadeIn(duration: slMotion(context, 320.ms), curve: Curves.easeOut)
        .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms), curve: Curves.easeOut);
  }

  Widget _photo() {
    if (photoUrl == null || photoUrl!.isEmpty) {
      return const SLPhotoPlaceholder(height: 120, radius: 0);
    }
    return CachedNetworkImage(
      imageUrl: photoUrl!,
      height: 120,
      width: double.infinity,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 250),
      placeholder: (_, __) => const SLPhotoPlaceholder(height: 120, radius: 0),
      errorWidget: (_, __, ___) => const SLPhotoPlaceholder(height: 120, radius: 0),
    );
  }
}
```

- [ ] **Step 4: Run to verify it passes**

```bash
flutter test test/widgets/gig_photo_card_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 5: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing (69).

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/widgets/gig_photo_card.dart mobile/test/widgets/gig_photo_card_test.dart
git commit -m "feat(mobile): add SLGigPhotoCard shared photo-hero gig card"
```

---

### Task 5: Fix the `create_gig_screen.dart` persistence regression

**Context:** The working tree already has 967 uncommitted lines of good new work on this screen (mandatory-photo validation, stricter checklist validation, form-key validation, category icons) — but `_save()` was rewritten to stop calling the real API: it fakes a 600ms delay and either mutates `_existingGig`'s fields directly or inserts into `MockData.mockGigs`. Nothing persists to the backend. This task restores real persistence while keeping the new validation.

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart` (imports; the `_save()` method, currently lines 215-274)
- Test: `mobile/test/screens/worker/create_gig_screen_test.dart` (new file and new directory)

**Interfaces:**
- Consumes: `GigController.createGig(...)` / `.updateGig(...)` / `.uploadPhoto(Uint8List)` (already exist in `mobile/lib/state/app_state.dart:1105-1211`, unchanged).

- [ ] **Step 1: Write the failing test**

Create `mobile/test/screens/worker/create_gig_screen_test.dart`:

```dart
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/create_gig_screen.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/services/gig_service.dart';
import 'package:servlocal/state/app_state.dart';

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
  testWidgets('saving edits to an existing gig calls the real GigService instead of mock data', (tester) async {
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
      photos: [Uint8List.fromList(List.filled(10, 0))],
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
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/screens/worker/create_gig_screen_test.dart
```

Expected: FAIL — `fakeGigService.updateGigCalled` is `false` (the current `_save()` never calls it).

- [ ] **Step 3: Restore the imports**

In `mobile/lib/screens/worker/create_gig_screen.dart`, change the import block (currently lines 1-9):

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';
```

to:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';
```

(`../../data/mock_data.dart` is dropped — `MockData` is used nowhere else in this file once `_save()` is fixed in the next step.)

- [ ] **Step 4: Rewrite `_save()`**

Replace the entire method (currently lines 215-274) with:

```dart
  Future<void> _save() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    // Strict Validation: Minimum 1 Mandatory Photo (Up to 3 Max)
    if (_photos.isEmpty) {
      slSnack(context, 'At least 1 photo is mandatory for your service gig', icon: Icons.image_not_supported_outlined);
      return;
    }

    setState(() => _isSaving = true);

    final gigController = context.read<GigController>();
    final title = _titleCtl.text.trim();
    final priceStr = _priceCtl.text.trim();
    final priceNum = double.tryParse(priceStr) ?? 0.0;
    final desc = _descCtl.text.trim();

    try {
      final photoUrls = <String>[];
      for (final bytes in _photos) {
        photoUrls.add(await gigController.uploadPhoto(bytes));
      }

      if (_existingGig != null) {
        final updated = await gigController.updateGig(
          id: _existingGig!.id,
          title: title,
          categoryName: _category,
          price: priceNum,
          priceType: _priceType,
          turnaround: _turnaround,
          whatsIncluded: List.from(_points),
          description: desc.isEmpty ? 'Professional $_category service.' : desc,
          photoUrls: photoUrls,
        );
        updated.photos = List.from(_photos);

        if (mounted) {
          setState(() => _isSaving = false);
          slSnack(context, 'Gig "$title" updated successfully!');
          Navigator.pop(context, updated);
        }
      } else {
        final newGig = await gigController.createGig(
          categoryName: _category,
          title: title,
          description: desc.isEmpty ? 'Professional $_category service delivered with high quality.' : desc,
          price: priceNum,
          priceType: _priceType,
          turnaround: _turnaround,
          whatsIncluded: List.from(_points),
          photoUrls: photoUrls,
        );
        newGig.photos = List.from(_photos);

        if (mounted) {
          setState(() => _isSaving = false);
          slSnack(context, 'Gig "$title" published successfully!');
          Navigator.pop(context, newGig);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        slSnack(context, 'Failed to save gig: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
            icon: Icons.error_outline);
      }
    }
  }
```

- [ ] **Step 5: Run to verify it passes**

```bash
flutter test test/screens/worker/create_gig_screen_test.dart
```

Expected: PASS (1 test).

- [ ] **Step 6: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing (70).

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/test/screens/worker/create_gig_screen_test.dart
git commit -m "fix(mobile): restore real gig persistence in create/edit save flow"
```

---

### Task 6: Retrofit Explore Gigs onto `SLGigPhotoCard`

**Files:**
- Modify: `mobile/lib/screens/client/explore_screen.dart` (imports; `_gigsSkeletons()` currently lines 211-227; the gig-list `ListView` currently lines 247-268; the `_GigCard` class currently starting line 1033)
- Modify: `mobile/test/screens/client/explore_screen_test.dart` (extend)

**Interfaces:**
- Consumes: `SLGigPhotoCard` (Task 4), `CatalogController.isFavourite(Pro)` / `.toggleFavourite(Pro)` (already exist in `mobile/lib/state/app_state.dart:186,192`).

- [ ] **Step 1: Write the failing test**

Append to `mobile/test/screens/client/explore_screen_test.dart` (inside the existing `void main() { ... }`, after the existing `testWidgets` block):

```dart
  testWidgets('tapping a gig card favorite heart toggles CatalogController', (tester) async {
    await tester.pumpWidget(_buildExploreTestWidget());
    await tester.pumpAndSettle();

    final heart = find.byIcon(Icons.favorite_border_rounded);
    expect(heart, findsWidgets);

    await tester.tap(heart.first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
  });
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/screens/client/explore_screen_test.dart
```

Expected: FAIL — no `Icons.favorite_border_rounded` in the tree yet (the current `_GigCard` has no favorite control).

- [ ] **Step 3: Add the new imports**

In `mobile/lib/screens/client/explore_screen.dart`, add to the existing import block (currently lines 1-15):

```dart
import '../../widgets/gig_photo_card.dart';
import '../../widgets/motion.dart';
```

- [ ] **Step 4: Replace the skeleton loading with the shimmer `SLSkeletonCard`**

Replace `_gigsSkeletons()` (currently lines 211-227):

```dart
  Widget _gigsSkeletons() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
      children: [
        for (int i = 0; i < 3; i++) ...[
          Container(
            height: 120,
            decoration: BoxDecoration(
              color: SL.bgSubtle,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
```

with:

```dart
  Widget _gigsSkeletons() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
      children: const [
        SLSkeletonCard(),
        SizedBox(height: 14),
        SLSkeletonCard(),
        SizedBox(height: 14),
        SLSkeletonCard(),
      ],
    );
  }
```

- [ ] **Step 5: Add pull-to-refresh and pass an index to each card**

Replace the gig-list `ListView` branch (currently lines 247-268):

```dart
                              : ListView(
                                  padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
                                  children: [
                                    Text.rich(
                                      TextSpan(children: [
                                        TextSpan(
                                            text: '${_gigsResults.length} service gig${_gigsResults.length == 1 ? '' : 's'}',
                                            style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.ink)),
                                        const TextSpan(text: ' available near you'),
                                      ]),
                                      style: SL.manrope(12.5, color: SL.muted),
                                    ),
                                    const SizedBox(height: 10),
                                    for (final gig in _gigsResults) ...[
                                      _GigCard(
                                        gig: gig,
                                        onTapDetail: () => showGigDetailSheet(context, gig),
                                      ),
                                      const SizedBox(height: 14),
                                    ],
                                  ],
                                )))
```

with:

```dart
                              : RefreshIndicator(
                                  color: SL.teal,
                                  onRefresh: () => context.read<GigController>().loadBrowseGigs(),
                                  child: ListView(
                                    padding: const EdgeInsets.fromLTRB(22, 10, 22, 110),
                                    children: [
                                      Text.rich(
                                        TextSpan(children: [
                                          TextSpan(
                                              text: '${_gigsResults.length} service gig${_gigsResults.length == 1 ? '' : 's'}',
                                              style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.ink)),
                                          const TextSpan(text: ' available near you'),
                                        ]),
                                        style: SL.manrope(12.5, color: SL.muted),
                                      ),
                                      const SizedBox(height: 10),
                                      for (var i = 0; i < _gigsResults.length; i++) ...[
                                        _GigCard(
                                          gig: _gigsResults[i],
                                          onTapDetail: () => showGigDetailSheet(context, _gigsResults[i]),
                                          animationIndex: i,
                                        ),
                                        const SizedBox(height: 14),
                                      ],
                                    ],
                                  ),
                                )))
```

- [ ] **Step 6: Rebuild `_GigCard` on `SLGigPhotoCard`**

Replace the entire `_GigCard` class (currently starting at line 1033) with:

```dart
class _GigCard extends StatelessWidget {
  const _GigCard({required this.gig, required this.onTapDetail, this.animationIndex = 0});
  final ServiceGig gig;
  final VoidCallback onTapDetail;
  final int animationIndex;

  Pro get _pro => Pro(
        id: gig.workerId,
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
      );

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final pro = _pro;
    final isFavourite = catalog.isFavourite(pro);

    return SLGigPhotoCard(
      animationIndex: animationIndex,
      categoryLabel: gig.category,
      title: gig.title,
      descriptionText: gig.description,
      onTitleTap: onTapDetail,
      photoUrl: gig.photoUrls.isNotEmpty ? gig.photoUrls.first : null,
      trailingPhotoControl: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          context.read<CatalogController>().toggleFavourite(pro);
        },
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92), shape: BoxShape.circle),
          child: Icon(
            isFavourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 16,
            color: isFavourite ? SL.heart : SL.hint,
          ),
        )
            .animate(target: isFavourite ? 1 : 0)
            .scaleXY(begin: 1, end: 1.25, duration: slMotion(context, 350.ms), curve: Curves.elasticOut),
      ),
      infoRow: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: SL.avatarTeal, shape: BoxShape.circle),
                child: Text(gig.workerAvatar, style: SL.sora(13, weight: FontWeight.w800, color: Colors.white)),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: SL.greenBright,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(gig.workerName,
                          style: SL.manrope(13, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 4),
                    const SLVerifiedIcon(),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.star_rounded, size: 14, color: SL.amber),
                    const SizedBox(width: 3),
                    Text('${gig.workerRating} (${gig.reviewCount})',
                        style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.ink)),
                    const SizedBox(width: 8),
                    Text('·  ${gig.turnaround}', style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      footer: Column(
        children: [
          if (gig.whatsIncluded.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: gig.whatsIncluded.take(2).map((item) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: SL.bgSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SL.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 12, color: SL.teal),
                      const SizedBox(width: 4),
                      Text(item, style: SL.manrope(11, weight: FontWeight.w600, color: SL.body)),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () {
                    final bookingCtl = context.read<BookingController>();
                    bookingCtl.startFor(pro);
                    bookingCtl.update((d) {
                      d.issueType = gig.title;
                      d.description = gig.description;
                      final priceVal = double.tryParse(gig.price.replaceAll(RegExp(r'[^\d.]'), ''));
                      if (priceVal != null && priceVal > 0) {
                        d.visitFee = priceVal;
                        d.repairEst = 0;
                      }
                    });
                    Navigator.pushNamed(context, Routes.bookingTime);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: SL.teal,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text('Book Now', style: SL.sora(12.5, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: onTapDetail,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: SL.border, width: 1.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [Text('View Details', style: SL.sora(12.5, color: SL.ink))],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
```

This is a like-for-like behavior port (Book Now still calls `startFor`/`update`/navigates exactly as before; View Details still calls `onTapDetail`) plus the new photo-hero layout, favorite heart, and staggered entrance. It also fixes a real pre-existing display bug: the old card only ever checked `gig.photos` (local, in-memory bytes — empty for every gig fetched from the API) and never `gig.photoUrls` (the real Cloudinary URLs `ServiceGig.fromJson` populates), so a real gig's photo never actually rendered. `SLGigPhotoCard` checks `photoUrl` (now sourced from `gig.photoUrls.first`), fixing this.

- [ ] **Step 7: Run to verify it passes**

```bash
flutter test test/screens/client/explore_screen_test.dart
```

Expected: PASS (2 tests).

- [ ] **Step 8: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing (71).

- [ ] **Step 9: Commit**

```bash
git add mobile/lib/screens/client/explore_screen.dart mobile/test/screens/client/explore_screen_test.dart
git commit -m "feat(mobile): retrofit Explore Gigs onto SLGigPhotoCard with favorites and motion"
```

---

### Task 7: Add the status stepper and swipe actions to My Bookings

**Files:**
- Modify: `mobile/lib/screens/client/my_bookings_screen.dart` (imports; `_upcomingCard` currently lines 292-508; `_upcomingView`'s card loop currently lines 262-265; `_filterChip` currently lines 270-290; the two `SLEmptyState` call sites currently lines 199 and 673)
- Modify: `mobile/test/screens/client/my_bookings_screen_test.dart` (extend)

**Interfaces:**
- Consumes: `SLStatusStepper`, `bookingStepperStage` (Task 3), `slMotion` (Task 3).

- [ ] **Step 1: Write the failing test**

`mobile/test/screens/client/my_bookings_screen_test.dart` already has a `_buildTestWidget()` helper that seeds a `BookingController` with a `BookingStatus.confirmed` booking (`b1`, "Shower valve repair") via `initialBookings` and a `BookingStatus.past` one (`b2`). Add the import and a new `testWidgets` block to its existing `main()`:

```dart
import 'package:servlocal/widgets/status_stepper.dart';
```

```dart
  testWidgets('an upcoming confirmed booking card shows the status stepper', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.byType(SLStatusStepper), findsOneWidget);
  });
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/screens/client/my_bookings_screen_test.dart
```

Expected: FAIL — no `SLStatusStepper` in the tree yet.

- [ ] **Step 3: Add imports**

In `mobile/lib/screens/client/my_bookings_screen.dart`, add to the import block (currently lines 1-10):

```dart
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../widgets/motion.dart';
import '../../widgets/status_stepper.dart';
```

- [ ] **Step 4: Insert the stepper into `_upcomingCard`**

At the top of `_upcomingCard` (currently starting line 292), right after `final firstName = b.pro.name.split(' ').first;` (currently line 294), add:

```dart
    final stepperStage = bookingStepperStage(b);
```

Then replace the single `const SizedBox(height: 12),` that currently sits between the header `Row` (ending line 333) and the `// Appointment & Location Surface Box` `Container` (starting line 337) with:

```dart
          const SizedBox(height: 12),
          if (stepperStage != null) ...[
            SLStatusStepper(currentStage: stepperStage),
            const SizedBox(height: 12),
          ],
```

- [ ] **Step 5: Wrap the card in `Slidable` for swipe actions**

Still in `_upcomingCard`, change the method's `return SLCard(...)` (currently line 296) to wrap it:

```dart
    return Slidable(
      key: ValueKey(b.id),
      endActionPane: ActionPane(
        motion: const DrawerMotion(),
        extentRatio: 0.28,
        children: [
          if (b.status == BookingStatus.pending)
            SlidableAction(
              onPressed: (_) async {
                try {
                  await context.read<BookingController>().cancelBooking(b.id);
                  if (context.mounted) slSnack(context, 'Booking cancelled', icon: Icons.cancel_outlined);
                } catch (_) {
                  if (context.mounted) slSnack(context, 'Failed to cancel booking', icon: Icons.error_outline);
                }
              },
              backgroundColor: SL.redDark,
              foregroundColor: Colors.white,
              icon: Icons.close_rounded,
              label: 'Cancel',
              borderRadius: BorderRadius.circular(14),
            )
          else
            SlidableAction(
              onPressed: (_) =>
                  Navigator.pushNamed(context, Routes.chat, arguments: {'partner': b.pro.name}),
              backgroundColor: SL.teal,
              foregroundColor: Colors.white,
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Message',
              borderRadius: BorderRadius.circular(14),
            ),
        ],
      ),
      child: SLCard(
        radius: 18,
        shadow: SL.cardShadowLg,
        padding: const EdgeInsets.all(16),
        child: Column(
          // ... existing Column children, unchanged except for the stepper insertion above ...
        ),
      ),
    );
```

(Only the outer wrapping changes — the `Column`'s existing children stay as they are, with the stepper insertion from Step 4 added.)

- [ ] **Step 6: Stagger the card entrance**

In `_upcomingView` (currently lines 197-268), change the indexed loop (currently lines 262-265):

```dart
        else
          for (int i = 0; i < filtered.length; i++) ...[
            _upcomingCard(context, filtered[i]),
            const SizedBox(height: 14),
          ],
```

to wrap each card with the entrance animation:

```dart
        else
          for (int i = 0; i < filtered.length; i++) ...[
            _upcomingCard(context, filtered[i])
                .animate(delay: slMotion(context, (i * 90).ms))
                .fadeIn(duration: slMotion(context, 320.ms))
                .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
            const SizedBox(height: 14),
          ],
```

- [ ] **Step 7: Animate the filter chips**

Change `_filterChip` (currently lines 270-290) from `Container` to `AnimatedContainer` with a duration:

```dart
  Widget _filterChip(String label, UpcomingFilter filter) {
    final isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? SL.teal : SL.bgSubtle,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: isSelected ? SL.teal : SL.border),
          boxShadow: isSelected ? SL.cardShadow : null,
        ),
        child: Text(
          label,
          style: SL.manrope(12,
              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.white : SL.ink),
        ),
      ),
    );
  }
```

- [ ] **Step 8: Bounce in the empty states**

Wrap both `SLEmptyState` instances (currently line 199 in `_upcomingView` and line 673 in `_pastList`) with an entrance animation. For example, the one in `_upcomingView`:

```dart
      return SLEmptyState(
        icon: Icons.event_available_outlined,
        title: 'No upcoming bookings',
        subtitle: 'Book a trusted local pro and your appointments will show up here.',
        action: SizedBox(
          width: 190,
          child: SLPrimaryButton('Explore pros', onTap: () => Navigator.pushNamed(context, Routes.explore)),
        ),
      ).animate().scale(
            begin: const Offset(.85, .85),
            end: const Offset(1, 1),
            curve: Curves.elasticOut,
            duration: slMotion(context, 500.ms),
          );
```

Apply the same `.animate().scale(...)` wrap to the `_pastList` empty state.

- [ ] **Step 9: Run to verify it passes**

```bash
flutter test test/screens/client/my_bookings_screen_test.dart
```

Expected: PASS.

- [ ] **Step 10: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing.

- [ ] **Step 11: Commit**

```bash
git add mobile/lib/screens/client/my_bookings_screen.dart mobile/test/screens/client/my_bookings_screen_test.dart
git commit -m "feat(mobile): add status stepper, swipe actions, and motion to My Bookings"
```

---

### Task 8: Retrofit My Gigs onto `SLGigPhotoCard`

**Files:**
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart` (imports; `_buildWorkerGigCard` currently lines 359-~525; the "Client Bookings" `_headerTabButton` call currently lines 132-138; `_headerTabButton` itself currently lines 187-237)
- Test: `mobile/test/screens/worker/services_pricing_screen_test.dart` (new file, new directory already created by Task 5)

**Interfaces:**
- Consumes: `SLGigPhotoCard` (Task 4), `slMotion` (Task 3).

- [ ] **Step 1: Write the failing test**

Create `mobile/test/screens/worker/services_pricing_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/worker/services_pricing_screen.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/widgets/gig_photo_card.dart';

Widget _buildTestWidget() {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => BookingController()),
      ChangeNotifierProvider(create: (_) => GigController()),
    ],
    child: const MaterialApp(home: ServicesPricingScreen()),
  );
}

void main() {
  testWidgets('My Gigs list renders gig cards as SLGigPhotoCard', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.byType(SLGigPhotoCard), findsWidgets);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/screens/worker/services_pricing_screen_test.dart
```

Expected: FAIL — `_buildWorkerGigCard` doesn't build an `SLGigPhotoCard` yet.

- [ ] **Step 3: Add imports**

Add to the import block in `mobile/lib/screens/worker/services_pricing_screen.dart` (currently lines 1-10):

```dart
import '../../widgets/gig_photo_card.dart';
import '../../widgets/motion.dart';
```

- [ ] **Step 4: Rebuild `_buildWorkerGigCard` on `SLGigPhotoCard`**

Replace the whole method (currently lines 359-~525, ending where the "6. BOTTOM ACTION BUTTONS" `Row` closes and the enclosing `SLCard`/method close) with:

```dart
  Widget _buildWorkerGigCard(ServiceGig gig, int index, List<Booking> allBookings) {
    final gigBookingsCount = allBookings
        .where((b) => b.service.toLowerCase().contains(gig.category.toLowerCase()) || b.service == gig.title)
        .length;

    return SLGigPhotoCard(
      animationIndex: index,
      categoryLabel: gig.category,
      title: gig.title,
      descriptionText: gig.description,
      photoUrl: gig.photoUrls.isNotEmpty ? gig.photoUrls.first : null,
      onTitleTap: () async {
        final deleted = await Navigator.pushNamed(context, Routes.workerGigDetail, arguments: gig);
        if (deleted == true) {
          setState(() => _myGigs.removeAt(index));
        } else {
          setState(() {});
        }
      },
      trailingPhotoControl: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92), borderRadius: BorderRadius.circular(99)),
        child: Transform.scale(
          scale: 0.85,
          child: Switch.adaptive(
            value: gig.isActive,
            activeThumbColor: SL.teal,
            onChanged: (val) async {
              HapticFeedback.lightImpact();
              setState(() => gig.isActive = val);
              if (gig.id.isNotEmpty) {
                try {
                  await context.read<GigController>().setGigActive(gig, val);
                } catch (_) {}
              }
              if (mounted) slSnack(context, gig.isActive ? 'Gig activated' : 'Gig paused');
            },
          ),
        ),
      ),
      infoRow: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: gig.price, style: SL.sora(16.5, weight: FontWeight.w800, color: SL.teal)),
              TextSpan(
                  text: ' ${gig.priceType.toLowerCase()} · ${gig.turnaround}',
                  style: SL.manrope(11, color: SL.muted)),
            ]),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.visibility_outlined, size: 13, color: SL.muted),
              const SizedBox(width: 4),
              Text('${gig.viewsCount} views', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
              const SizedBox(width: 10),
              const Icon(Icons.event_available_outlined, size: 13, color: SL.muted),
              const SizedBox(width: 4),
              Text('$gigBookingsCount bookings', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
              const SizedBox(width: 10),
              const Icon(Icons.star_rounded, size: 13, color: SL.amber),
              const SizedBox(width: 3),
              Text('${gig.workerRating} (${gig.reviewCount})',
                  style: SL.manrope(11.5, color: SL.ink, weight: FontWeight.w700)),
            ],
          ),
        ],
      ),
      footer: Column(
        children: [
          if (gig.whatsIncluded.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: gig.whatsIncluded.take(2).map((item) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: SL.bgSubtle,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: SL.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 12, color: SL.teal),
                      const SizedBox(width: 4),
                      Text(item, style: SL.manrope(11, weight: FontWeight.w600, color: SL.body)),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () => setState(() {
                    _filteredGigTitle = gig.title;
                    _currentTab = WorkerGigsTab.bookingRequests;
                    _selectedBookingFilter = BookingFilterStatus.all;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(12), boxShadow: SL.cardShadow),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.confirmation_number_outlined, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text('Bookings ($gigBookingsCount)', style: SL.sora(12.5, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: GestureDetector(
                  onTap: () async {
                    final deleted = await Navigator.pushNamed(context, Routes.workerGigDetail, arguments: gig);
                    if (deleted == true) {
                      setState(() => _myGigs.removeAt(index));
                    } else {
                      setState(() {});
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: SL.border, width: 1.4), borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.article_outlined, size: 15, color: SL.ink),
                        const SizedBox(width: 6),
                        Text('View Details', style: SL.sora(12.5, color: SL.ink)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
```

- [ ] **Step 5: Add the pulsing badge to the "Client Bookings" tab**

In `_headerTabButton` (currently lines 187-237), add a `pulseBadge` parameter and wrap the badge container when set:

```dart
  Widget _headerTabButton({
    required String title,
    required bool isSelected,
    String? badge,
    bool isBadgeMint = false,
    bool pulseBadge = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: isSelected
              ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 6, offset: Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: SL.sora(12.5,
                  weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? SL.ink : Colors.white),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Builder(builder: (context) {
                final chip = Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isBadgeMint ? const Color(0xFFE0F2F1) : SL.bgSubtle)
                        : Colors.white.withValues(alpha: .25),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge,
                    style: SL.manrope(10.5,
                        weight: FontWeight.w800,
                        color: isSelected ? (isBadgeMint ? SL.tealDeep : SL.body) : Colors.white),
                  ),
                );
                if (!pulseBadge) return chip;
                return chip
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scaleXY(begin: 1, end: 1.15, duration: slMotion(context, 700.ms));
              }),
            ],
          ],
        ),
      ),
    );
  }
```

Then update the "Client Bookings" tab button call (currently lines 132-138):

```dart
                    Expanded(
                      child: _headerTabButton(
                        title: 'Client Bookings',
                        isSelected: _currentTab == WorkerGigsTab.bookingRequests,
                        badge: pendingCount > 0 ? '$pendingCount' : null,
                        pulseBadge: pendingCount > 0,
                        onTap: () => setState(() => _currentTab = WorkerGigsTab.bookingRequests),
                      ),
                    ),
```

- [ ] **Step 6: Run to verify it passes**

```bash
flutter test test/screens/worker/services_pricing_screen_test.dart
```

Expected: PASS.

- [ ] **Step 7: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing.

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/screens/worker/services_pricing_screen.dart mobile/test/screens/worker/services_pricing_screen_test.dart
git commit -m "feat(mobile): retrofit My Gigs onto SLGigPhotoCard with live stats and pulsing badge"
```

---

### Task 9: Add the status stepper and motion to Worker Bookings

**Files:**
- Modify: `mobile/lib/screens/worker/worker_jobs_screen.dart` (imports; `build()` currently lines 32-154; `_bookingCard` currently lines 207-321; `_requestCard` currently lines 342-476; `_pendingItems` currently lines 323-340)
- Test: `mobile/test/screens/worker/worker_jobs_screen_test.dart` (new file)

**Interfaces:**
- Consumes: `SLStatusStepper`, `bookingStepperStage` (Task 3), `slMotion` (Task 3).

- [ ] **Step 1: Write the failing test**

Create `mobile/test/screens/worker/worker_jobs_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/worker_jobs_screen.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';
import 'package:servlocal/widgets/status_stepper.dart';

Booking _confirmedBooking() => Booking(
      ref: 'BK-#TEST01',
      pro: Pro(
        id: 'pro-1',
        name: 'Marcus Johnson',
        initials: 'MJ',
        gradient: SL.avatarTeal,
        trade: 'Plumbing',
        rating: '4.9',
        reviews: '12 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: r'$95',
        bio: 'Licensed Master Plumber',
      ),
      service: 'Kitchen Deep Clean',
      dateLabel: '8/10/2026',
      timeLabel: '2:00 PM',
      address: '142 Market St',
      total: 95,
      status: BookingStatus.confirmed,
      clientName: 'Sarah Jenkins',
      clientInitials: 'SJ',
    );

void main() {
  testWidgets('a confirmed job card shows the status stepper', (tester) async {
    final bookingController = BookingController(initialBookings: [_confirmedBooking()]);

    await tester.pumpWidget(
      ChangeNotifierProvider<BookingController>.value(
        value: bookingController,
        child: const MaterialApp(home: WorkerJobsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SLStatusStepper), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run to verify it fails**

```bash
flutter test test/screens/worker/worker_jobs_screen_test.dart
```

Expected: FAIL — no `SLStatusStepper` in the tree yet.

- [ ] **Step 3: Add imports**

Add to the import block in `mobile/lib/screens/worker/worker_jobs_screen.dart` (currently lines 1-10):

```dart
import 'package:confetti/confetti.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../widgets/motion.dart';
import '../../widgets/status_stepper.dart';
```

- [ ] **Step 4: Add confetti state and the count-up earnings chip**

In `_WorkerJobsScreenState` (currently starts line 20), add state and lifecycle:

```dart
class _WorkerJobsScreenState extends State<WorkerJobsScreen> {
  int _tab = 0;
  int _lastCompletedCount = -1;
  late final ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 1));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BookingController>().loadBookings();
    });
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }
```

In `build()` (currently lines 32-154), right after `completed` and `totalEarnings` are computed (currently lines 36-46), add the completion-transition check:

```dart
    if (_lastCompletedCount != -1 && completed.length > _lastCompletedCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _confettiController.play());
    }
    _lastCompletedCount = completed.length;
```

Replace the static earnings `Text` (currently lines 91-92):

```dart
                                Text('\$${totalEarnings.toStringAsFixed(0)} Earned',
                                    style: SL.sora(12, weight: FontWeight.w800, color: Colors.white)),
```

with a count-up using Flutter's built-in `TweenAnimationBuilder` (no new package needed for this one):

```dart
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: totalEarnings),
                                  duration: slMotion(context, 900.ms),
                                  builder: (_, value, __) => Text('\$${value.toStringAsFixed(0)} Earned',
                                      style: SL.sora(12, weight: FontWeight.w800, color: Colors.white)),
                                ),
```

Add the confetti overlay as a third child of the outer `Stack` (currently lines 51-151, sitting alongside `Column(...)` and the `Align(...WorkerNavBar)`):

```dart
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: 1.5708, // straight down, in radians
                numberOfParticles: 24,
                maxBlastForce: 18,
                minBlastForce: 8,
                gravity: 0.3,
                colors: const [SL.teal, SL.tealMint, SL.gold, SL.greenBright],
              ),
            ),
```

- [ ] **Step 5: Insert the stepper into `_bookingCard` and `_requestCard`**

In `_bookingCard` (currently lines 207-321), right after `const SLStatusBadge.confirmed(),` `Row` closes (currently line 233) and before the "Job details container" comment (currently lines 235-236), insert:

```dart
          const SizedBox(height: 12),
          SLStatusStepper(currentStage: bookingStepperStage(b) ?? 1),
```

(A booking reaching `_bookingCard` always comes from `controller.confirmed`, i.e. `BookingStatus.confirmed`, so `bookingStepperStage` never actually returns null here — the `?? 1` is just a defensive fallback, not expected to trigger.)

In `_requestCard` (currently lines 342-476), right after the header `Row` closes (currently line 370, after the `SLStatusBadge.proposed()`/`.requested()` conditional) and before the "Appointment & Fee Card" comment (currently lines 371-373), insert:

```dart
          const SizedBox(height: 12),
          SLStatusStepper(currentStage: bookingStepperStage(b) ?? 0),
```

- [ ] **Step 6: Stagger entrance and add swipe-to-message on confirmed cards**

In `build()`'s upcoming-tab branch (currently lines 135-140):

```dart
                          : [
                              for (final b in confirmed) ...[
                                _bookingCard(context, b),
                                const SizedBox(height: 14),
                              ],
                            ],
```

change to an indexed loop with staggered entrance and a `Slidable` wrapper:

```dart
                          : [
                              for (var i = 0; i < confirmed.length; i++) ...[
                                Slidable(
                                  key: ValueKey(confirmed[i].id),
                                  endActionPane: ActionPane(
                                    motion: const DrawerMotion(),
                                    extentRatio: 0.24,
                                    children: [
                                      SlidableAction(
                                        onPressed: (_) => Navigator.pushNamed(context, Routes.chat,
                                            arguments: confirmed[i].clientName),
                                        backgroundColor: SL.teal,
                                        foregroundColor: Colors.white,
                                        icon: Icons.chat_bubble_outline_rounded,
                                        label: 'Message',
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ],
                                  ),
                                  child: _bookingCard(context, confirmed[i])
                                      .animate(delay: slMotion(context, (i * 90).ms))
                                      .fadeIn(duration: slMotion(context, 320.ms))
                                      .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ],
```

Also stagger `_pendingItems` (currently lines 323-340):

```dart
  List<Widget> _pendingItems(BuildContext context, List<Booking> requests) {
    if (requests.isEmpty) {
      return const [
        SizedBox(height: 40),
        SLEmptyState(
          icon: Icons.inbox_outlined,
          title: 'No pending requests',
          subtitle: 'When a client requests your service, it will appear here to accept or reschedule.',
        ),
      ];
    }
    return [
      for (var i = 0; i < requests.length; i++) ...[
        _requestCard(context, requests[i])
            .animate(delay: slMotion(context, (i * 90).ms))
            .fadeIn(duration: slMotion(context, 320.ms))
            .slideY(begin: .08, end: 0, duration: slMotion(context, 320.ms)),
        const SizedBox(height: 14),
      ],
    ];
  }
```

- [ ] **Step 7: Run to verify it passes**

```bash
flutter test test/screens/worker/worker_jobs_screen_test.dart
```

Expected: PASS.

- [ ] **Step 8: Analyze and full suite**

```bash
flutter analyze
flutter test
```

Expected: `No issues found!`, all passing.

- [ ] **Step 9: Commit**

```bash
git add mobile/lib/screens/worker/worker_jobs_screen.dart mobile/test/screens/worker/worker_jobs_screen_test.dart
git commit -m "feat(mobile): add status stepper, swipe-to-message, count-up, and confetti to Worker Bookings"
```

---

### Task 10: Full verification pass

**Files:** none (verification only).

- [ ] **Step 1: Full analyze**

```bash
cd mobile && flutter analyze
```

Expected: `No issues found!`

- [ ] **Step 2: Full test suite**

```bash
flutter test
```

Expected: `All tests passed!` (the pre-existing 55, plus new tests from Tasks 2-9).

- [ ] **Step 3: Manual click-through**

Use `preview_start` with `{name: "mobile-web"}` (already configured in `.claude/launch.json`) to run the app in a browser tab. Click through, in order:
1. Explore Gigs — confirm cards fade/rise in, tap a favorite heart and confirm it fills and bounces, pull down to refresh.
2. My Bookings (the Explore tab's second segment) — confirm the status stepper renders on an upcoming booking, swipe a card to confirm the Cancel/Message action reveals.
3. My Gigs (worker) — confirm cards show a photo, stats row, and a working active/paused toggle; confirm the "Client Bookings" tab badge pulses when there are pending requests.
4. Worker Bookings — confirm the stepper renders, the "$X Earned" chip counts up on load, swiping a confirmed job reveals Message.

Take a screenshot of each of the four screens as proof.

- [ ] **Step 4: Check console/network for errors**

Use `read_console_messages` (onlyErrors: true) and `read_network_requests` to confirm no new errors were introduced.

- [ ] **Step 5: Report**

Summarize what changed, what was verified, and flag the two explicitly out-of-scope items (`worker_gig_details_screen.dart` and the booking detail screens not yet redesigned) for a future pass.
