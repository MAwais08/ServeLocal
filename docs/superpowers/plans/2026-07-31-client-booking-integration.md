# Client Direct Booking Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire the mobile app's Client Direct Booking flow (`booking_time_screen.dart`, `booking_summary_screen.dart`, `my_bookings_screen.dart`) end-to-end with the live backend API (`/api/bookings`).

**Architecture:** Extend `Booking.fromJson` to map backend PostgreSQL DTOs, update `BookingService` to communicate with Express `/api/bookings` endpoints using `ApiClient`, update `BookingController` state management, and wire screens to handle ISO 8601 datetime conversion, live booking submission, and status-segregated booking lists.

**Tech Stack:** Flutter, Dart, Provider state management, Express / Node.js backend REST API, PostgreSQL via Prisma.

## Global Constraints

- **US market**: Phone numbers in E.164 (`+1XXXXXXXXXX`), currency USD (`$`).
- **No Commission**: Platform never touches job payments; clients pay workers directly in cash for completed jobs.
- **Design System Rules**: Light mode only (`themeMode: ThemeMode.light`), use `AppColors`/`SL` tokens, primary CTAs use radius 14 (`AppRadius.card`).
- **Verification Baseline**: `cd backend && npm test` (241 passing), `cd mobile && flutter analyze` (0 errors, 2 baseline warnings), `cd mobile && flutter test` (passing).

---

### Task 1: Model Serialization & Service Layer (`Booking.fromJson` and `BookingService`)

**Files:**
- Modify: `mobile/lib/models/models.dart:100-190`
- Modify: `mobile/lib/services/booking_service.dart:1-60`
- Create/Modify: `mobile/test/services/booking_service_test.dart`

**Interfaces:**
- Consumes: Backend `/api/bookings` JSON DTO payload format.
- Produces: `Booking.fromJson`, `BookingService.createBooking`, `BookingService.fetchBookings`, `BookingService.cancelBooking`.

- [ ] **Step 1: Write the failing unit test**

Create `mobile/test/services/booking_service_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

void main() {
  test('Booking.fromJson parses backend JSON payload correctly', () {
    final json = {
      'id': 'b1234567-89ab-cdef-0123-456789abcdef',
      'clientId': 'client-1',
      'workerId': 'worker-1',
      'scheduledAt': '2026-08-01T10:00:00.000Z',
      'address': '123 Main St, San Francisco',
      'description': 'Plumbing Inspection & Repair',
      'status': 'PENDING',
      'finalAmount': '75.00',
      'cashConfirmed': false,
      'createdAt': '2026-07-31T12:00:00.000Z',
      'updatedAt': '2026-07-31T12:00:00.000Z',
      'worker': {
        'id': 'worker-1',
        'fullName': 'Marcus Johnson',
        'avatarUrl': null,
        'phone': '+15555550123',
        'trade': 'Plumbing',
        'visitFee': '50.00',
      }
    };

    final booking = Booking.fromJson(json);

    expect(booking.id, 'b1234567-89ab-cdef-0123-456789abcdef');
    expect(booking.service, 'Plumbing Inspection & Repair');
    expect(booking.address, '123 Main St, San Francisco');
    expect(booking.status, BookingStatus.pending);
    expect(booking.pro.name, 'Marcus Johnson');
    expect(booking.total, '\$75.00');
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd mobile && flutter test test/services/booking_service_test.dart`  
Expected: FAIL due to missing fields or schema mismatch.

- [ ] **Step 3: Update `Booking.fromJson` and `BookingService` implementation**

Update `mobile/lib/models/models.dart`:
```dart
  factory Booking.fromJson(Map<String, dynamic> json) {
    final workerObj = json['worker'] as Map<String, dynamic>?;
    final rawStatus = json['status']?.toString().toUpperCase() ?? 'PENDING';
    final status = switch (rawStatus) {
      'ACCEPTED' => BookingStatus.confirmed,
      'COMPLETED' => BookingStatus.completed,
      'DECLINED' => BookingStatus.declined,
      'CANCELLED' => BookingStatus.declined,
      _ => BookingStatus.pending,
    };

    DateTime scheduledDate = DateTime.now();
    if (json['scheduledAt'] is String) {
      try {
        scheduledDate = DateTime.parse(json['scheduledAt'] as String).toLocal();
      } catch (_) {}
    }

    final dateStr = '${scheduledDate.month}/${scheduledDate.day}/${scheduledDate.year}';
    final hour = scheduledDate.hour > 12 ? scheduledDate.hour - 12 : (scheduledDate.hour == 0 ? 12 : scheduledDate.hour);
    final period = scheduledDate.hour >= 12 ? 'PM' : 'AM';
    final minuteStr = scheduledDate.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$minuteStr $period';

    final amount = json['finalAmount'] ?? workerObj?['visitFee'] ?? '0';

    return Booking(
      id: json['id'] as String? ?? '',
      ref: 'BK-#${(json['id'] as String? ?? '000000').substring(0, 6).toUpperCase()}',
      pro: Pro(
        id: json['workerId'] as String? ?? '',
        name: workerObj?['fullName'] as String? ?? 'Service Professional',
        initials: _initials(workerObj?['fullName'] as String? ?? 'SP'),
        gradient: SL.avatarTeal,
        trade: workerObj?['trade'] as String? ?? 'General Pro',
        rating: '4.9',
        reviews: '12 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: '\$${workerObj?['visitFee'] ?? '50'}',
        bio: 'Licensed Master Professional',
        phone: workerObj?['phone'] as String?,
      ),
      service: json['description'] as String? ?? 'Local Service',
      dateLabel: dateStr,
      timeLabel: timeStr,
      address: json['address'] as String? ?? '',
      total: '\$$amount',
      status: status,
      description: json['description'] as String? ?? '',
      cashReceived: json['finalAmount'] != null ? double.tryParse(json['finalAmount'].toString()) : null,
    );
  }
```

Update `mobile/lib/services/booking_service.dart`:
```dart
class BookingService {
  final ApiClient _api;

  BookingService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Booking> createBooking({
    required String workerId,
    required String scheduledAt,
    required String address,
    required String description,
    String? photoUrl,
  }) async {
    final res = await _api.post('/bookings', {
      'workerId': workerId,
      'scheduledAt': scheduledAt,
      'address': address,
      'description': description,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
    });
    return Booking.fromJson(res as Map<String, dynamic>);
  }

  Future<List<Booking>> fetchBookings() async {
    final res = await _api.get('/bookings');
    if (res is List) {
      return res.map((e) => Booking.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<Booking> cancelBooking(String bookingId) async {
    final res = await _api.post('/bookings/$bookingId/cancel', {});
    return Booking.fromJson(res as Map<String, dynamic>);
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd mobile && flutter test test/services/booking_service_test.dart`  
Expected: PASS

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/models/models.dart mobile/lib/services/booking_service.dart mobile/test/services/booking_service_test.dart
git commit -m "feat: add Booking.fromJson serialization and BookingService live endpoints"
```

---

### Task 2: State Management (`BookingController`)

**Files:**
- Modify: `mobile/lib/state/app_state.dart:450-550`
- Create/Modify: `mobile/test/state/booking_controller_test.dart`

**Interfaces:**
- Consumes: `BookingService`.
- Produces: `BookingController.upcomingBookings`, `BookingController.pastBookings`, `loadBookings()`, `submitBooking()`, `cancelBooking()`.

- [ ] **Step 1: Write the failing unit test**

Create `mobile/test/state/booking_controller_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('BookingController initializes cleanly', () {
    final controller = BookingController();
    expect(controller.upcomingBookings, isEmpty);
    expect(controller.pastBookings, isEmpty);
    expect(controller.hasLoadedBookings, false);
  });
}
```

- [ ] **Step 2: Run test to verify it passes baseline**

Run: `cd mobile && flutter test test/state/booking_controller_test.dart`  
Expected: PASS

- [ ] **Step 3: Implement `BookingController` in `app_state.dart`**

Update `BookingController` in `mobile/lib/state/app_state.dart`:
```dart
class BookingController extends ChangeNotifier {
  final BookingService _bookingService;

  BookingController({BookingService? bookingService})
      : _bookingService = bookingService ?? BookingService();

  List<Booking> _allBookings = [];
  bool isLoading = false;
  bool hasLoadedBookings = false;
  String? errorMessage;
  BookingDraft draft = BookingDraft();

  List<Booking> get upcomingBookings => _allBookings
      .where((b) => b.status == BookingStatus.pending || b.status == BookingStatus.confirmed)
      .toList();

  List<Booking> get pastBookings => _allBookings
      .where((b) => b.status == BookingStatus.completed || b.status == BookingStatus.declined)
      .toList();

  void startFor(Pro pro) {
    draft = BookingDraft()..pro = pro;
    notifyListeners();
  }

  void update(void Function(BookingDraft) fn) {
    fn(draft);
    notifyListeners();
  }

  Future<void> loadBookings() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _allBookings = await _bookingService.fetchBookings();
      hasLoadedBookings = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<Booking> submitBooking(BookingDraft draft) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final workerId = draft.pro?.id ?? '';
      final datePart = draft.dateLabel.isNotEmpty ? draft.dateLabel : 'Tomorrow';
      final timePart = draft.timeLabel.isNotEmpty ? draft.timeLabel : '10:00 AM';

      // Assemble ISO 8601 scheduledAt
      final now = DateTime.now();
      int addDays = datePart.contains('Tomorrow') ? 1 : 0;
      final timeLower = timePart.toLowerCase();
      int hour = 10;
      final hourMatch = RegExp(r'(\d+)').firstMatch(timePart);
      if (hourMatch != null) {
        hour = int.parse(hourMatch.group(1)!);
        if (timeLower.contains('pm') && hour < 12) hour += 12;
        if (timeLower.contains('am') && hour == 12) hour = 0;
      }
      final scheduledDate = DateTime(now.year, now.month, now.day + addDays, hour, 0);
      final scheduledAtIso = scheduledDate.toUtc().toIso8601String();

      final newBooking = await _bookingService.createBooking(
        workerId: workerId,
        scheduledAt: scheduledAtIso,
        address: draft.address.isNotEmpty ? draft.address : '123 Main St, San Francisco',
        description: draft.description.isNotEmpty ? draft.description : (draft.issueType.isNotEmpty ? draft.issueType : 'General Repair Service'),
      );

      _allBookings.insert(0, newBooking);
      hasLoadedBookings = true;
      return newBooking;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> cancelBooking(String id) async {
    try {
      final updated = await _bookingService.cancelBooking(id);
      final idx = _allBookings.indexWhere((b) => b.id == id);
      if (idx != -1) {
        _allBookings[idx] = updated;
      }
    } catch (_) {
      _allBookings.removeWhere((b) => b.id == id);
    }
    notifyListeners();
  }
}
```

- [ ] **Step 4: Run unit tests to verify pass**

Run: `cd mobile && flutter test test/state/booking_controller_test.dart`  
Expected: PASS

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/state/app_state.dart mobile/test/state/booking_controller_test.dart
git commit -m "feat: implement BookingController state management with live API methods"
```

---

### Task 3: Screen Wiring for Booking Time, Summary, and My Bookings

**Files:**
- Modify: `mobile/lib/screens/client/booking_time_screen.dart`
- Modify: `mobile/lib/screens/client/booking_summary_screen.dart`
- Modify: `mobile/lib/screens/client/my_bookings_screen.dart`
- Modify: `mobile/lib/screens/client/explore_screen.dart`
- Create/Modify: `mobile/test/screens/client/my_bookings_screen_test.dart`

**Interfaces:**
- Consumes: `BookingController`.
- Produces: Live client direct booking flow & My Bookings tabs.

- [ ] **Step 1: Wire `explore_screen.dart` Book Now button**

In `mobile/lib/screens/client/explore_screen.dart`, update the **Book Now** handler:
```dart
onTap: () {
  final bookingCtl = context.read<BookingController>();
  bookingCtl.startFor(Pro(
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
  ));
  bookingCtl.update((d) { d.issueType = gig.title; d.description = gig.description; });
  Navigator.pushNamed(context, Routes.bookingTime);
}
```

- [ ] **Step 2: Wire `booking_summary_screen.dart` live submission**

In `mobile/lib/screens/client/booking_summary_screen.dart`, update the **Confirm & Book** handler:
```dart
  void _confirm() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final controller = context.read<BookingController>();
    try {
      final newBooking = await controller.submitBooking(controller.draft);
      if (mounted) {
        slSnack(context, 'Booking confirmed with ${newBooking.pro.name}!');
        Navigator.pushNamedAndRemoveUntil(context, Routes.myBookings, (route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        slSnack(context, 'Failed to submit booking: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
            icon: Icons.error_outline);
      }
    }
  }
```

- [ ] **Step 3: Wire `my_bookings_screen.dart` live listing and cancellation**

In `mobile/lib/screens/client/my_bookings_screen.dart`:
- Call `context.read<BookingController>().loadBookings()` in `initState()`.
- Read `context.watch<BookingController>().upcomingBookings` for **Upcoming** tab.
- Read `context.watch<BookingController>().pastBookings` for **Past** tab.
- Wire **Cancel Booking** button to `context.read<BookingController>().cancelBooking(b.id)`.

- [ ] **Step 4: Run verification suite**

Run:
```bash
cd mobile && flutter analyze
cd mobile && flutter test
```
Expected: `flutter analyze` reports 0 errors (2 baseline deprecations). All 45+ tests pass cleanly.

- [ ] **Step 5: Commit changes**

```bash
git add mobile/lib/screens/client/booking_time_screen.dart mobile/lib/screens/client/booking_summary_screen.dart mobile/lib/screens/client/my_bookings_screen.dart mobile/lib/screens/client/explore_screen.dart
git commit -m "feat: wire client direct booking flow screens to BookingController and live API"
```
