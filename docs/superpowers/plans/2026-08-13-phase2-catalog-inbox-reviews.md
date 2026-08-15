# Phase 2 — Catalog, Ratings, Messages Inbox, Reviews, Categories Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire five mock-backed mobile screens (catalog/search/favourites, rating display, messages inbox, reviews list, categories browse) onto their already-built-but-unused backend services, fixing three live bugs uncovered along the way (`Pro.fromJson`'s rating key, `CatalogService`'s response-shape/path/body mismatches, and the messages inbox's broken chat-navigation arguments).

**Architecture:** Every item reuses the controller-calls-service-calls-`ApiClient` shape established by Phase 1's `ChatController`/`JobController` rewrites. `CatalogService`, `ReviewService.getWorkerReviews`, and `ChatService.getConversations()` already exist and are already correct — this plan is mostly about (a) fixing a handful of real bugs in the services nobody had exercised yet, and (b) rewriting the `*Controller`/screen pairs that currently read `MockData.*` to call them instead.

**Tech Stack:** Flutter/Dart, `provider` for state, `http` via the existing `ApiClient` wrapper, `flutter_test` widget/unit tests.

**Design doc:** `docs/superpowers/specs/2026-08-13-phase2-catalog-inbox-reviews-design.md`. Two corrections discovered during planning that go beyond what that doc anticipated:
1. The design doc's Scope item 1 didn't know `CatalogService.fetchFavourites()`/`addFavourite()` have their own separate, real bugs beyond the `fetchProsFromApi` one already known: the real `GET /favourites` returns raw `{favourites: [{id, clientId, workerId, createdAt}]}` join rows with **no worker/trade/bio/rating data** — `Pro.fromJson` cannot turn one of these into a meaningful `Pro`. The fix enriches each favourite by calling the already-correct `fetchProProfile(workerId)` per id. `addFavourite` also POSTs to the wrong path with the wrong body shape (`/favourites/$workerId` + `{}` instead of `/favourites` + `{workerId: ...}`). Both are fixed in Task 1, since Task 2 depends on `CatalogService` being fully correct first.
2. `Pro.fromJson`'s `avgRating`/`reviewCount` fix — originally assigned to the "Rating/review display" design item — is pulled forward into Task 1, since Task 1's own tests need `Pro.fromJson` to correctly parse real backend shapes to be meaningful, and Task 3 (rating display call sites) then only has to worry about swapping *readers*, not the parser.

## Global Constraints

- Every new/changed service method follows this repo's existing pattern: `final ApiClient _api; ServiceName({ApiClient? api}) : _api = api ?? ApiClient();`. Never construct `http` calls directly — always through `ApiClient.get/post/patch/delete/postMultipart`.
- Test convention: a `class FakeApiClient extends ApiClient` overriding only the methods a test needs, returning canned responses — see `mobile/test/services/booking_service_test.dart:6-15` for the exact pattern. Every new/changed service and controller gets tests in this style.
- `flutter analyze` must report 0 issues after every task (this repo's baseline is 0 issues — don't introduce new ones). Run it after each task's code changes, before running tests.
- This plan is mostly mobile-side. One backend task exists (Task 4 — see its own note for why: the "rating display" item's research found the design doc's backend-change-free assumption didn't hold for 6 of the 9 call sites, and the user chose a small backend addition over the alternatives). Everywhere else, where a real backend response shape doesn't give the mobile side something it wants (e.g. no per-category worker count, no enriched favourite rows), the mobile side either works around it (favourites: fetch-then-enrich) or the UI element is dropped (category worker count, messages inbox "Bookings" tab and "online" dot — approved product decisions, not gaps to silently paper over).
- `Pro`'s existing field shape (`id, name, initials, gradient, trade, rating, reviews, distance, response, price, priceLabel, bio, phone` — `mobile/lib/data/mock_data.dart:13-76`) does not change in this plan; only how its `rating`/`reviews` fields get populated from JSON changes.

---

## Task 1: Fix `CatalogService` bugs and `Pro.fromJson`'s rating key

**Files:**
- Modify: `mobile/lib/services/catalog_service.dart` (`fetchProsFromApi`, `fetchFavourites`, `addFavourite`)
- Modify: `mobile/lib/data/mock_data.dart` (`Pro.fromJson`)
- Test: `mobile/test/services/catalog_service_test.dart` (create), `mobile/test/data/mock_data_test.dart` (create)

**Interfaces:**
- Consumes: `ApiClient.get(String path)`, `ApiClient.post(String path, Map<String, dynamic> body)`, `ApiClient.delete(String path)` (existing, `mobile/lib/services/api_client.dart:66,78,110`).
- Produces: `CatalogService.fetchProsFromApi({String? query}) → Future<List<Pro>>` (now correctly reads `{workers: [...]}` and uses the `q` query param). `CatalogService.fetchFavourites() → Future<List<Pro>>` (now resolves each raw favourite row's `workerId` into a full `Pro` via `fetchProProfile`). `CatalogService.addFavourite(String workerId) → Future<void>` (now posts to the correct path/body). `Pro.fromJson` now reads `avgRating`/`reviewCount` correctly. Task 2 (`CatalogController` rewire) depends on all three `CatalogService` methods behaving exactly as fixed here.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/services/catalog_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/catalog_service.dart';

/// Path-aware fake: some tests here (fetchFavourites) need two different
/// responses for two different calls in one method, so this keys canned
/// responses by path rather than returning one static mockResponse like the
/// simpler FakeApiClient pattern in booking_service_test.dart.
class FakeApiClient extends ApiClient {
  final Map<String, dynamic> responses;
  final List<String> pathsCalled = [];
  Map<String, dynamic>? lastPostBody;
  String? lastPostPath;

  FakeApiClient(this.responses);

  @override
  Future<dynamic> get(String path) async {
    pathsCalled.add(path);
    return responses[path];
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    lastPostPath = path;
    lastPostBody = body;
    return responses[path];
  }

  @override
  Future<dynamic> delete(String path) async {
    pathsCalled.add(path);
    return responses[path];
  }
}

void main() {
  group('fetchProsFromApi', () {
    test('unwraps the {workers: [...]} response and uses the q query param', () async {
      final api = FakeApiClient({
        '/workers/search?q=plumb': {
          'workers': [
            {
              'id': 'w1',
              'trade': 'Plumber',
              'user': {'fullName': 'Jane Doe'},
              'avgRating': 4.5,
              'reviewCount': 12,
              'visitFee': 80,
              'bio': 'Licensed plumber',
            },
          ],
          'page': 1,
          'limit': 20,
        },
      });
      final service = CatalogService(api: api);

      final result = await service.fetchProsFromApi(query: 'plumb');

      expect(result.length, 1);
      expect(result.first.name, 'Jane Doe');
      expect(result.first.rating, '4.5');
    });

    test('falls back to the cached list when the response has no workers array', () async {
      final api = FakeApiClient({'/workers/search': <String, dynamic>{}});
      final service = CatalogService(api: api);
      final before = service.allPros();

      final result = await service.fetchProsFromApi();

      expect(result, before);
    });
  });

  group('fetchFavourites', () {
    test('resolves each favourite workerId into a full Pro via fetchProProfile', () async {
      final api = FakeApiClient({
        '/favourites': {
          'favourites': [
            {'id': 'f1', 'clientId': 'c1', 'workerId': 'w1', 'createdAt': '2026-01-01T00:00:00.000Z'},
          ],
        },
        '/workers/profile/w1': {
          'id': 'w1',
          'trade': 'Plumber',
          'user': {'fullName': 'Jane Doe'},
          'avgRating': 4.5,
          'reviewCount': 12,
          'visitFee': 80,
          'bio': 'Licensed plumber',
        },
      });
      final service = CatalogService(api: api);

      final result = await service.fetchFavourites();

      expect(result.length, 1);
      expect(result.first.id, 'w1');
      expect(result.first.name, 'Jane Doe');
    });

    test('returns an empty list when the response has no favourites array', () async {
      final api = FakeApiClient({'/favourites': <String, dynamic>{}});
      final service = CatalogService(api: api);

      final result = await service.fetchFavourites();

      expect(result, isEmpty);
    });
  });

  group('addFavourite', () {
    test('posts to /favourites with workerId in the body', () async {
      final api = FakeApiClient({'/favourites': <String, dynamic>{}});
      final service = CatalogService(api: api);

      await service.addFavourite('w1');

      expect(api.lastPostPath, '/favourites');
      expect(api.lastPostBody, {'workerId': 'w1'});
    });
  });
}
```

Add to `mobile/test/data/mock_data_test.dart` (create):

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/data/mock_data.dart';

void main() {
  group('Pro.fromJson', () {
    test('parses rating from avgRating and reviews from reviewCount', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
        'avgRating': 4.5,
        'reviewCount': 12,
        'visitFee': 80,
        'bio': 'Licensed plumber',
      });

      expect(pro.rating, '4.5');
      expect(pro.reviews, '12 reviews');
    });

    test('falls back to 5.0 rating when avgRating is null (no reviews yet)', () {
      final pro = Pro.fromJson({
        'id': 'w1',
        'trade': 'Plumber',
        'user': {'fullName': 'Jane Doe'},
        'avgRating': null,
        'reviewCount': 0,
      });

      expect(pro.rating, '5.0');
      expect(pro.reviews, '0 reviews');
    });
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/services/catalog_service_test.dart test/data/mock_data_test.dart`
Expected: FAIL — `fetchProsFromApi` still checks `res is List` (always false against the `{workers: [...]}` fixture) and still queries `?query=` not `?q=`; `fetchFavourites` still checks `res is List` (false against `{favourites: [...]}`) and doesn't call `fetchProProfile`; `addFavourite` posts to `/favourites/w1` not `/favourites`; `Pro.fromJson` reads `json['rating']` (absent from the fixtures) so `pro.rating` is `'5.0'` in the first `mock_data_test.dart` test where `'4.5'` is expected.

- [ ] **Step 3: Fix `CatalogService.fetchProsFromApi`**

In `mobile/lib/services/catalog_service.dart`, change:

```dart
  Future<List<Pro>> fetchProsFromApi({String? query}) async {
    final path = (query != null && query.isNotEmpty)
        ? '/workers/search?query=${Uri.encodeComponent(query)}'
        : '/workers/search';
    final res = await _api.get(path);
    if (res is List) {
      final list = res.map((e) => Pro.fromJson(e as Map<String, dynamic>)).toList();
      if (list.isNotEmpty) {
        _cachedPros.clear();
        _cachedPros.addAll(list);
      }
      return list.isNotEmpty ? list : List.unmodifiable(_cachedPros);
    }
    return List.unmodifiable(_cachedPros);
  }
```

to:

```dart
  Future<List<Pro>> fetchProsFromApi({String? query}) async {
    final path = (query != null && query.isNotEmpty)
        ? '/workers/search?q=${Uri.encodeComponent(query)}'
        : '/workers/search';
    final res = await _api.get(path);
    if (res is Map<String, dynamic> && res['workers'] is List) {
      final list = (res['workers'] as List)
          .map((e) => Pro.fromJson(e as Map<String, dynamic>))
          .toList();
      if (list.isNotEmpty) {
        _cachedPros.clear();
        _cachedPros.addAll(list);
      }
      return list.isNotEmpty ? list : List.unmodifiable(_cachedPros);
    }
    return List.unmodifiable(_cachedPros);
  }
```

- [ ] **Step 4: Fix `CatalogService.fetchFavourites`**

In `mobile/lib/services/catalog_service.dart`, change:

```dart
  Future<List<Pro>> fetchFavourites() async {
    final res = await _api.get('/favourites');
    if (res is List) {
      return res.map((e) => Pro.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }
```

to:

```dart
  Future<List<Pro>> fetchFavourites() async {
    final res = await _api.get('/favourites');
    if (res is Map<String, dynamic> && res['favourites'] is List) {
      final workerIds = (res['favourites'] as List)
          .whereType<Map<String, dynamic>>()
          .map((f) => f['workerId'] as String?)
          .whereType<String>()
          .toList();
      final pros = await Future.wait(workerIds.map(fetchProProfile));
      return pros.whereType<Pro>().toList();
    }
    return [];
  }
```

- [ ] **Step 5: Fix `CatalogService.addFavourite`**

In `mobile/lib/services/catalog_service.dart`, change:

```dart
  Future<void> addFavourite(String workerId) async {
    await _api.post('/favourites/$workerId', {});
  }
```

to:

```dart
  Future<void> addFavourite(String workerId) async {
    await _api.post('/favourites', {'workerId': workerId});
  }
```

`removeFavourite` (`DELETE /favourites/$workerId`) already matches the real route — no change needed.

- [ ] **Step 6: Fix `Pro.fromJson`'s rating key**

In `mobile/lib/data/mock_data.dart`, change:

```dart
    final trade = json['trade'] as String? ?? 'General Pro';
    final ratingVal = json['rating'];
    final ratingStr = ratingVal != null ? ratingVal.toString() : '5.0';
```

to:

```dart
    final trade = json['trade'] as String? ?? 'General Pro';
    final ratingVal = json['avgRating'];
    final ratingStr = ratingVal != null ? ratingVal.toString() : '5.0';
```

- [ ] **Step 7: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/services/catalog_service_test.dart test/data/mock_data_test.dart`
Expected: PASS (all 7 tests).

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/services/catalog_service.dart mobile/lib/data/mock_data.dart mobile/test/services/catalog_service_test.dart mobile/test/data/mock_data_test.dart
git commit -m "fix: correct CatalogService response-shape/path bugs and Pro.fromJson's rating key"
```

---

## Task 2: Rewire `CatalogController`'s favourites onto the real API

**Files:**
- Modify: `mobile/lib/state/app_state.dart` (`CatalogController`)
- Modify: `mobile/lib/screens/client/favourites_screen.dart` (convert to `StatefulWidget`, load favourites, async toggle)
- Modify: `mobile/lib/screens/client/pro_profile_screen.dart` (load favourites on init, async toggle)
- Test: `mobile/test/state/catalog_controller_test.dart` (create)

**Interfaces:**
- Consumes: `CatalogService.fetchFavourites/addFavourite/removeFavourite` from Task 1.
- Produces: `CatalogController({CatalogService? service})`. `Future<void> loadFavourites()`. `bool isLoadingFavourites`. `String? errorMessage`. `bool isFavourite(Pro pro)` (now id-keyed). `List<Pro> get favourites` (now real). `int get favouritesCount`. `Future<bool> toggleFavourite(Pro pro)` (now async, optimistic-update-with-revert — **signature change from the current sync `bool toggleFavourite`**; every caller must add `await`). `Pro get viewing` / `void view(Pro pro)` are unchanged — they already just hold whatever `Pro` a caller last passed in, which works correctly once callers hold real `Pro`s (Tasks 3-4).

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/state/catalog_controller_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

Pro _pro(String id, String name) => Pro(
      id: id,
      name: name,
      initials: 'JD',
      gradient: SL.avatarTeal,
      trade: 'Plumber',
      rating: '4.5',
      reviews: '12 reviews',
      distance: '2.5 mi',
      response: '< 15 min',
      price: r'$80',
      bio: 'Licensed plumber',
    );

class FakeCatalogService extends CatalogService {
  List<Pro> favouritesToReturn = [];
  String? lastAddedId;
  String? lastRemovedId;
  bool throwOnAdd = false;
  bool throwOnRemove = false;

  @override
  Future<List<Pro>> fetchFavourites() async => favouritesToReturn;

  @override
  Future<void> addFavourite(String workerId) async {
    lastAddedId = workerId;
    if (throwOnAdd) throw Exception('Failed to add favourite');
  }

  @override
  Future<void> removeFavourite(String workerId) async {
    lastRemovedId = workerId;
    if (throwOnRemove) throw Exception('Failed to remove favourite');
  }
}

void main() {
  test('loadFavourites populates favourites from the service', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);

    await catalog.loadFavourites();

    expect(catalog.favouritesCount, 1);
    expect(catalog.favourites.first.name, 'Jane Doe');
    expect(catalog.isLoadingFavourites, isFalse);
  });

  test('isFavourite checks by Pro.id, not name', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    expect(catalog.isFavourite(_pro('w1', 'A different display name')), isTrue);
    expect(catalog.isFavourite(_pro('w2', 'Jane Doe')), isFalse);
  });

  test('toggleFavourite on a non-favourite adds it optimistically and calls addFavourite', () async {
    final service = FakeCatalogService();
    final catalog = CatalogController(service: service);

    final result = await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(result, isTrue);
    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isTrue);
    expect(service.lastAddedId, 'w1');
  });

  test('toggleFavourite on a favourite removes it optimistically and calls removeFavourite', () async {
    final service = FakeCatalogService()..favouritesToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    final result = await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(result, isFalse);
    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isFalse);
    expect(service.lastRemovedId, 'w1');
  });

  test('toggleFavourite reverts the optimistic add if addFavourite fails', () async {
    final service = FakeCatalogService()..throwOnAdd = true;
    final catalog = CatalogController(service: service);

    await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isFalse);
    expect(catalog.errorMessage, isNotNull);
  });

  test('toggleFavourite reverts the optimistic remove if removeFavourite fails', () async {
    final service = FakeCatalogService()
      ..favouritesToReturn = [_pro('w1', 'Jane Doe')]
      ..throwOnRemove = true;
    final catalog = CatalogController(service: service);
    await catalog.loadFavourites();

    await catalog.toggleFavourite(_pro('w1', 'Jane Doe'));

    expect(catalog.isFavourite(_pro('w1', 'Jane Doe')), isTrue);
    expect(catalog.errorMessage, isNotNull);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/state/catalog_controller_test.dart`
Expected: FAIL — `CatalogController` has no constructor accepting `service`, no `loadFavourites`/`isLoadingFavourites`/`errorMessage`, `isFavourite`/`favourites` still key off `MockData.pros` by name, `toggleFavourite` is sync not async.

- [ ] **Step 3: Rewrite `CatalogController`**

In `mobile/lib/state/app_state.dart`, replace the entire `CatalogController` class (currently lines 170-203, from `/// Favourited pros...` through the closing `}` right before `SignupController`) with:

```dart
/// The pro currently open on the profile screen, plus the client's real,
/// server-backed favourites list (keyed by [Pro.id], not name).
class CatalogController extends ChangeNotifier {
  final CatalogService _service;

  CatalogController({CatalogService? service}) : _service = service ?? CatalogService();

  Pro _viewing = MockData.marcus;
  List<Pro> _favourites = [];
  bool isLoadingFavourites = false;
  String? errorMessage;

  Pro get viewing => _viewing;
  void view(Pro pro) {
    _viewing = pro;
    notifyListeners();
  }

  Future<void> loadFavourites() async {
    isLoadingFavourites = true;
    errorMessage = null;
    notifyListeners();
    try {
      _favourites = await _service.fetchFavourites();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoadingFavourites = false;
      notifyListeners();
    }
  }

  bool isFavourite(Pro pro) => _favourites.any((p) => p.id == pro.id);
  int get favouritesCount => _favourites.length;
  List<Pro> get favourites => List.unmodifiable(_favourites);

  /// Optimistically updates, then confirms against the API; reverts and sets
  /// [errorMessage] on failure. Returns true if the pro is now a favourite,
  /// false if it was removed.
  Future<bool> toggleFavourite(Pro pro) async {
    final wasFavourite = isFavourite(pro);
    if (wasFavourite) {
      _favourites.removeWhere((p) => p.id == pro.id);
      notifyListeners();
      try {
        await _service.removeFavourite(pro.id);
      } catch (e) {
        _favourites.add(pro);
        errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        notifyListeners();
      }
      return false;
    } else {
      _favourites.add(pro);
      notifyListeners();
      try {
        await _service.addFavourite(pro.id);
      } catch (e) {
        _favourites.removeWhere((p) => p.id == pro.id);
        errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        notifyListeners();
      }
      return true;
    }
  }
}
```

Add the import for `CatalogService` near the top of `app_state.dart` if not already present (check first — `GigController` already depends on it, so it's very likely already imported; only add if missing):

```dart
import '../services/catalog_service.dart';
```

- [ ] **Step 4: Update `favourites_screen.dart` — convert to `StatefulWidget`, load on init, await the toggle**

In `mobile/lib/screens/client/favourites_screen.dart`, replace:

```dart
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final favs = catalog.favourites;
```

with:

```dart
class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key});

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CatalogController>().loadFavourites();
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final favs = catalog.favourites;
```

(Every other method/widget in the file stays inside this new `_FavouritesScreenState` class exactly as it was inside the old `FavouritesScreen` class — only the class declaration and the `build` method's opening two lines change; the closing brace count is unchanged since `StatefulWidget`'s `State` class has the same nesting depth as the old `StatelessWidget`.)

Then, in the same file, replace the tap handler at (originally) line 104:

```dart
              context.read<CatalogController>().toggleFavourite(pro);
```

with:

```dart
              context.read<CatalogController>().toggleFavourite(pro).then((added) {
                if (!context.mounted) return;
                slSnack(context, added ? '${pro.name} added to favourites' : '${pro.name} removed from favourites',
                    icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded);
              });
```

(This also fixes the pre-existing bug where this screen's snack text always said "removed" regardless of the real result — it now reads the actual returned value, matching the pattern `pro_profile_screen.dart` already uses correctly.)

- [ ] **Step 5: Update `pro_profile_screen.dart` — load favourites on init, await the toggle**

In `mobile/lib/screens/client/pro_profile_screen.dart`, find the `State` class for `ProProfileScreen` (it's already a `StatefulWidget` per the presence of `context.watch`/`context.read` inside instance methods — confirm by reading the file's class declaration) and add an `initState` that loads favourites the same way, if one doesn't already exist; if `initState` already exists, add the load call inside it rather than creating a second one:

```dart
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CatalogController>().loadFavourites();
    });
  }
```

Then change:

```dart
                final added = context.read<CatalogController>().toggleFavourite(pro);
                slSnack(context,
                    added
                        ? '${pro.name} added to favourites'
                        : '${pro.name} removed from favourites',
                    icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded);
```

to:

```dart
                context.read<CatalogController>().toggleFavourite(pro).then((added) {
                  if (!context.mounted) return;
                  slSnack(context,
                      added
                          ? '${pro.name} added to favourites'
                          : '${pro.name} removed from favourites',
                      icon: added ? Icons.favorite_rounded : Icons.favorite_border_rounded);
                });
```

- [ ] **Step 6: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues. If `explore_screen.dart`'s `_GigCard.toggleFavourite(pro)` call (around line 1072) now shows an `unawaited_futures` or unused-value warning because `toggleFavourite` returns a `Future<bool>` instead of `void`, that's expected and is Task 3's job to fix (Explore screen wiring) — confirm the warning is confined to that one file/line; anything else newly broken is a real problem to fix now.

Run: `cd mobile && flutter test test/state/catalog_controller_test.dart`
Expected: PASS (all 6 tests).

Run: `cd mobile && flutter test test/screens/client/favourites_screen_test.dart` if that file exists (check via Glob first) — since `FavouritesScreen` changed from `StatelessWidget` to `StatefulWidget`, an existing test's `find.byType(FavouritesScreen)` or similar should still work (Flutter widget lookups are unaffected by Stateless/Stateful), but confirm it still passes; if it doesn't exist, skip this.

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/lib/screens/client/favourites_screen.dart mobile/lib/screens/client/pro_profile_screen.dart mobile/test/state/catalog_controller_test.dart
git commit -m "feat: rewire CatalogController favourites onto the real /favourites API"
```

---

## Task 3: Wire the home screen's pro carousels onto real data

**Scope correction found during planning:** the design doc's "unblocks home carousel" referred only to `home_screen.dart`'s two pro carousels (confirmed by direct read of `mobile/lib/screens/client/home_screen.dart` and `mobile/lib/screens/client/explore_screen.dart`). `explore_screen.dart`'s own `_results`/`_catalog.searchPros()` machinery is **not** wired to any visible pro-card list — `ExploreTab` only has `{ gigs, myBookings }` (`explore_screen.dart:29`), and `_results.length` is used in exactly one place, a cosmetic count inside a filter-refinement bottom sheet's "Show N Results" button (`explore_screen.dart:988-990`). There is no pros tab/grid to wire. Fixing that dead code's data source would be effort spent on a screen nobody sees; **out of scope**, not silently dropped.

**Files:**
- Modify: `mobile/lib/state/app_state.dart` (`CatalogController` — add browse-pros state)
- Modify: `mobile/lib/screens/client/home_screen.dart` (`_topRatedCarousel`, the two `_mostBookedRow` call sites)
- Test: `mobile/test/state/catalog_controller_test.dart` (extend)

**Interfaces:**
- Consumes: `CatalogService.fetchProsFromApi` from Task 1; `CatalogController` from Task 2.
- Produces: `CatalogController.browsePros → List<Pro>`, `hasLoadedBrowsePros → bool`, `isLoadingBrowsePros → bool`, `Future<void> ensureBrowseProsLoaded()` (idempotent — no-ops if already loaded or loading, so it's safe to call from `build()` on every rebuild).

- [ ] **Step 1: Write the failing test**

Add to `mobile/test/state/catalog_controller_test.dart` (append inside `main()`, after the existing tests):

```dart
  test('ensureBrowseProsLoaded populates browsePros once and is a no-op on repeat calls', () async {
    final service = FakeCatalogService()..proResultsToReturn = [_pro('w1', 'Jane Doe')];
    final catalog = CatalogController(service: service);

    await catalog.ensureBrowseProsLoaded();
    await catalog.ensureBrowseProsLoaded();

    expect(catalog.browsePros.length, 1);
    expect(catalog.hasLoadedBrowsePros, isTrue);
    expect(service.fetchProsFromApiCallCount, 1);
  });
```

Add the supporting fields/override to `FakeCatalogService` in the same file — change:

```dart
class FakeCatalogService extends CatalogService {
  List<Pro> favouritesToReturn = [];
  String? lastAddedId;
  String? lastRemovedId;
  bool throwOnAdd = false;
  bool throwOnRemove = false;

  @override
  Future<List<Pro>> fetchFavourites() async => favouritesToReturn;
```

to:

```dart
class FakeCatalogService extends CatalogService {
  List<Pro> favouritesToReturn = [];
  List<Pro> proResultsToReturn = [];
  int fetchProsFromApiCallCount = 0;
  String? lastAddedId;
  String? lastRemovedId;
  bool throwOnAdd = false;
  bool throwOnRemove = false;

  @override
  Future<List<Pro>> fetchProsFromApi({String? query}) async {
    fetchProsFromApiCallCount++;
    return proResultsToReturn;
  }

  @override
  Future<List<Pro>> fetchFavourites() async => favouritesToReturn;
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd mobile && flutter test test/state/catalog_controller_test.dart`
Expected: FAIL — `CatalogController` has no `browsePros`/`hasLoadedBrowsePros`/`ensureBrowseProsLoaded`; `FakeCatalogService` (base `CatalogService`) doesn't call `fetchProsFromApi` via any tracked path yet from the controller.

- [ ] **Step 3: Add browse-pros state to `CatalogController`**

In `mobile/lib/state/app_state.dart`, inside the `CatalogController` class from Task 2, add these fields and method (place them after the existing `errorMessage` field, before `Pro get viewing`):

```dart
  List<Pro> browsePros = [];
  bool hasLoadedBrowsePros = false;
  bool isLoadingBrowsePros = false;

  /// Idempotent — safe to call from build() on every rebuild; only the
  /// first call (per successful load) actually hits the network.
  Future<void> ensureBrowseProsLoaded() async {
    if (hasLoadedBrowsePros || isLoadingBrowsePros) return;
    isLoadingBrowsePros = true;
    notifyListeners();
    try {
      browsePros = await _service.fetchProsFromApi();
      hasLoadedBrowsePros = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoadingBrowsePros = false;
      notifyListeners();
    }
  }
```

- [ ] **Step 4: Run `flutter analyze` and the test**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/state/catalog_controller_test.dart`
Expected: PASS (all 7 tests).

- [ ] **Step 5: Wire `_topRatedCarousel` in `home_screen.dart`**

In `mobile/lib/screens/client/home_screen.dart`, at the top of `build()` (currently line 18, `Widget build(BuildContext context) {`), add a call to kick off the load — change:

```dart
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
```

to:

```dart
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.read<CatalogController>().ensureBrowseProsLoaded();
    });
    return AnnotatedRegion<SystemUiOverlayStyle>(
```

Then replace the two `_mostBookedRow` call sites at (currently) lines 67-69:

```dart
                      _mostBookedRow(context, MockData.pros[0], '32 booked'),
                      const SizedBox(height: 10),
                      _mostBookedRow(context, MockData.pros[2], '28 booked'),
```

with (badge now shows the pro's real review count instead of a fabricated "booked" figure — there's no booking-count concept in the schema; using `pro.reviews`, already real after Task 1, keeps the badge honest rather than inventing one):

```dart
                      for (final pro in context.watch<CatalogController>().browsePros.take(2)) ...[
                        _mostBookedRow(context, pro, pro.reviews),
                        const SizedBox(height: 10),
                      ],
```

Then replace the entire `_topRatedCarousel` method (currently lines 290-388, from `Widget _topRatedCarousel(BuildContext context) {` through its closing `}` right before `Widget _emergencyCard`) with:

```dart
  Widget _topRatedCarousel(BuildContext context) {
    final featured = context.watch<CatalogController>().browsePros.take(3).toList();
    if (featured.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 192,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        itemCount: featured.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final pro = featured[i];
          return GestureDetector(
            onTap: () {
              context.read<CatalogController>().view(pro);
              Navigator.pushNamed(context, Routes.proProfile);
            },
            child: Container(
              width: 172,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: SL.cardShadowLg,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      Container(
                        height: 96,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: pro.gradient,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          pro.initials,
                          style: SL.sora(28, weight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .92),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 11, color: SL.gold),
                              const SizedBox(width: 3),
                              Text(pro.rating,
                                  style: SL.manrope(10, weight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(pro.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(13.5, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('${pro.trade} · ${pro.distance}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(11.5, color: SL.muted)),
                          const SizedBox(height: 6),
                          Text('${pro.price} ${pro.priceLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
```

(This is a mechanical simplification of the original method: the hardcoded `featured` list of `(Pro, rating, meta, fee)` record tuples is replaced by a plain `List<Pro>` sourced from `CatalogController.browsePros`, and the three previously-standalone `rating`/`meta`/`fee` string variables are now derived directly from the real `Pro`'s own fields — `pro.rating`, `'${pro.trade} · ${pro.distance}'`, `'${pro.price} ${pro.priceLabel}'` — at their three exact use sites. No other line in the method changes.)

`_mostBookedRow(BuildContext context, Pro pro, String badge)` itself (now at the end of the file) needs no changes — it already takes a plain `Pro`.

- [ ] **Step 6: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as before this task (plus this task's new test), no new failures beyond the one known pre-existing `review_screen_test.dart` gap. If any existing `home_screen_test.dart` widget test asserts on `MockData.pros[0]`'s specific name/text appearing on screen, it will now fail (since the carousel is empty until `CatalogController.browsePros` loads) — if that file exists (check via Glob first), update its test setup to seed `browsePros` on a fake/real `CatalogController` the same way `chat_screen_test.dart` seeds `ChatController` in this codebase's Phase 1 precedent, rather than asserting on hardcoded mock names.

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/lib/screens/client/home_screen.dart mobile/test/state/catalog_controller_test.dart
git commit -m "feat: wire home screen pro carousels onto CatalogController's real browse-pros data"
```

---

## Task 4: Backend — add `avgRating`/`reviewCount` to gig list/detail endpoints

**Scope correction found during planning, confirmed with the user:** the design doc scoped this whole plan as backend-change-free. Research for the "rating display" item found that **none of the 9 originally-listed call sites have a live `Pro` object in scope** — most key off a bare worker-name string, and 6 of them (Explore's gig grid, gig detail sheet, and `worker_gig_details_screen.dart`) show a worker's rating *embedded in a gig card*, sourced from `ServiceGig.workerRating`/`reviewCount`, which `ServiceGig.fromJson` hardcodes to `0.0`/`0` because the gigs backend never sends them (confirmed: zero occurrences of `avgRating`/`reviewCount` anywhere in `backend/src/controllers/gigs.controller.ts`). Presented three options (small backend addition / accept N+1 `fetchProProfile` calls per card / drop the rating display from gig cards); the user chose the backend addition — it reuses the exact `_avg`/`_count` aggregate pattern `workers.controller.ts` already has for `searchWorkers`/`getWorkerProfile`, just applied to gigs' `workerId`s instead of a direct worker search.

**Files:**
- Modify: `backend/src/controllers/gigs.controller.ts` (`listGigs`, `getGig`)
- Test: `backend/tests/gigs.test.ts` (extend)

**Interfaces:**
- Consumes: `prisma.review.groupBy`/`prisma.review.aggregate` (existing Prisma client, same pattern as `backend/src/controllers/workers.controller.ts:156-166` and `:105-109`).
- Produces: `GET /api/gigs` and `GET /api/gigs/:id` responses now nest `avgRating: number | null` and `reviewCount: number` inside each gig's `worker` object. Task 5 (mobile `ServiceGig.fromJson` fix) depends on this exact nested shape.

- [ ] **Step 1: Write the failing tests**

Add to `backend/tests/gigs.test.ts`, inside the `describe('GET /api/gigs (Public List & Search)', ...)` block (after the existing `'filters by search query substring'` test):

```ts
    it('includes avgRating and reviewCount on each gig\'s worker, from real reviews', async () => {
      const ratedWorker = await prisma.worker.create({
        data: {
          email: `gig_rated_worker_${Date.now()}@example.com`,
          passwordHash: 'hashed',
          fullName: 'Rated Gig Worker',
          categoryId,
          trade: 'Electrician',
          visitFee: 60.0,
          verificationStatus: 'APPROVED',
          subscriptionStatus: 'ACTIVE',
        },
      });
      const ratedClient = await prisma.client.create({
        data: {
          email: `gig_rating_client_${Date.now()}@example.com`,
          passwordHash: 'hashed',
          fullName: 'Rating Client',
        },
      });

      const booking = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          workerId: ratedWorker.id,
          scheduledAt: new Date(Date.now() + 86400000).toISOString(),
          address: '142 Market St',
          description: 'Rewire a light fixture',
        });

      await request(app)
        .post(`/api/bookings/${booking.body.id}/accept`)
        .set('Authorization', `Bearer ${generateToken(ratedWorker.id, 'WORKER')}`);
      await request(app)
        .post(`/api/bookings/${booking.body.id}/complete`)
        .set('Authorization', `Bearer ${generateToken(ratedWorker.id, 'WORKER')}`)
        .send({ finalAmount: 60, cashConfirmed: true });
      await request(app)
        .post(`/api/bookings/${booking.body.id}/review`)
        .set('Authorization', `Bearer ${clientToken}`)
        .send({ rating: 4 });

      const gig = await prisma.gig.create({
        data: {
          workerId: ratedWorker.id,
          categoryId,
          title: 'Rated Gig For Rating Test',
          description: 'A gig created to verify avgRating flows through.',
          price: 60.0,
        },
      });

      const listRes = await request(app).get('/api/gigs');
      const listedGig = listRes.body.gigs.find((g: any) => g.id === gig.id);
      expect(listedGig.worker.avgRating).toBe(4);
      expect(listedGig.worker.reviewCount).toBe(1);

      const detailRes = await request(app).get(`/api/gigs/${gig.id}`);
      expect(detailRes.body.worker.avgRating).toBe(4);
      expect(detailRes.body.worker.reviewCount).toBe(1);

      await prisma.review.deleteMany({ where: { bookingId: booking.body.id } });
      await prisma.gig.deleteMany({ where: { id: gig.id } });
      await prisma.booking.deleteMany({ where: { id: booking.body.id } });
      await prisma.client.deleteMany({ where: { id: ratedClient.id } });
      await prisma.worker.deleteMany({ where: { id: ratedWorker.id } });
    });

    it('returns null avgRating and 0 reviewCount for a gig whose worker has no reviews', async () => {
      const res = await request(app).get('/api/gigs');
      const gigFromUnreviewedWorker = res.body.gigs.find((g: any) => g.worker.id === verifiedWorkerId);
      if (gigFromUnreviewedWorker) {
        expect(gigFromUnreviewedWorker.worker.avgRating).toBeNull();
        expect(gigFromUnreviewedWorker.worker.reviewCount).toBe(0);
      }
    });
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd backend && npx jest tests/gigs.test.ts -t "avgRating"`
Expected: FAIL — `listedGig.worker.avgRating`/`detailRes.body.worker.avgRating` are `undefined` (the field doesn't exist in the response yet).

- [ ] **Step 3: Add rating aggregation to `listGigs`**

In `backend/src/controllers/gigs.controller.ts`, change:

```ts
  const [gigs, total] = await Promise.all([
    prisma.gig.findMany({
      where: whereClause,
      orderBy: { createdAt: 'desc' },
      skip,
      take: limitNum,
      include: {
        category: { select: { id: true, name: true, group: true, icon: true } },
        worker: {
          select: {
            id: true,
            fullName: true,
            avatarUrl: true,
            trade: true,
            visitFee: true,
            location: true,
          },
        },
      },
    }),
    prisma.gig.count({ where: whereClause }),
  ]);

  res.status(200).json({ gigs, total, page: pageNum, limit: limitNum });
}
```

to:

```ts
  const [gigs, total] = await Promise.all([
    prisma.gig.findMany({
      where: whereClause,
      orderBy: { createdAt: 'desc' },
      skip,
      take: limitNum,
      include: {
        category: { select: { id: true, name: true, group: true, icon: true } },
        worker: {
          select: {
            id: true,
            fullName: true,
            avatarUrl: true,
            trade: true,
            visitFee: true,
            location: true,
          },
        },
      },
    }),
    prisma.gig.count({ where: whereClause }),
  ]);

  const gigWorkerIds = [...new Set(gigs.map((g) => g.workerId))];
  const ratingGroups =
    gigWorkerIds.length > 0
      ? await prisma.review.groupBy({
          by: ['targetId'],
          where: { targetId: { in: gigWorkerIds }, targetWasWorker: true },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];
  const ratingByWorkerId = new Map(ratingGroups.map((g) => [g.targetId, g]));

  const gigsWithRatings = gigs.map((gig) => {
    const rating = ratingByWorkerId.get(gig.workerId);
    return {
      ...gig,
      worker: {
        ...gig.worker,
        avgRating: rating?._avg.rating ?? null,
        reviewCount: rating?._count.rating ?? 0,
      },
    };
  });

  res.status(200).json({ gigs: gigsWithRatings, total, page: pageNum, limit: limitNum });
}
```

- [ ] **Step 4: Add rating aggregation to `getGig`**

In `backend/src/controllers/gigs.controller.ts`, change:

```ts
  // Increment views count atomically
  await prisma.gig.update({
    where: { id },
    data: { viewsCount: { increment: 1 } },
  });

  res.status(200).json(gig);
}
```

to:

```ts
  // Increment views count atomically
  await prisma.gig.update({
    where: { id },
    data: { viewsCount: { increment: 1 } },
  });

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: gig.workerId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...gig,
    worker: {
      ...gig.worker,
      avgRating: ratingAgg._avg.rating,
      reviewCount: ratingAgg._count.rating,
    },
  });
}
```

- [ ] **Step 5: Run the tests and full suite**

Run: `cd backend && npx jest tests/gigs.test.ts`
Expected: PASS (all tests in this file, including the 2 new ones).

Run: `cd backend && npm test`
Expected: same pass/fail count as this plan's baseline (re-run `npm test` once before starting this plan to establish the current baseline number, since CLAUDE.md flags the repo's documented test counts as stale) plus these 2 new passing tests; no new failures.

- [ ] **Step 6: Commit**

```bash
git add backend/src/controllers/gigs.controller.ts backend/tests/gigs.test.ts
git commit -m "feat: include avgRating/reviewCount on each gig's worker in list/detail responses"
```

---

## Task 5: Wire `ServiceGig`'s rating fields and the 6 gig-card rating displays

**Files:**
- Modify: `mobile/lib/models/models.dart` (`ServiceGig.fromJson`)
- Modify: `mobile/lib/screens/client/explore_screen.dart` (5 sites)
- Modify: `mobile/lib/screens/worker/worker_gig_details_screen.dart` (1 site — rating badge only; see note below)
- Test: `mobile/test/services/gig_service_test.dart` (extend)

**Interfaces:**
- Consumes: `avgRating`/`reviewCount` nested under each gig's `worker` object from Task 4.
- Produces: `ServiceGig.workerRating`/`reviewCount` now reflect real data. No other task depends on this beyond what's already fixed here.

**Note on `worker_gig_details_screen.dart`:** this screen's "Client Ratings & Reviews" section mixes a rating-summary badge (fixed here) with an actual list of individual review cards built from `MockData.reviews` (`gigReviews`, lines ~325-329 per plan-writing research). The review-*list* part is structurally the same problem Task 7/8 (Reviews) solves for `reviews_screen.dart` — it is fixed there, not here, to keep this task's diff to the one-line rating badge it's actually about.

- [ ] **Step 1: Write the failing test**

In `mobile/test/services/gig_service_test.dart`, change the fixture's `worker` object and add assertions — change:

```dart
      'category': {'id': 'cat-789', 'name': 'Plumbing'},
      'worker': {'id': 'worker-456', 'fullName': 'Marcus Johnson', 'trade': 'Plumber'}
    };

    final gig = ServiceGig.fromJson(json);

    expect(gig.id, 'gig-123');
    expect(gig.title, 'Emergency Leak Repair');
    expect(gig.category, 'Plumbing');
    expect(gig.price, '\$120.00');
    expect(gig.priceType, 'Flat Rate');
    expect(gig.workerName, 'Marcus Johnson');
    expect(gig.workerAvatar, 'MJ');
    expect(gig.photoUrls.length, 1);
    expect(gig.photoUrls.first, contains('cloudinary'));
  });
}
```

to:

```dart
      'category': {'id': 'cat-789', 'name': 'Plumbing'},
      'worker': {
        'id': 'worker-456',
        'fullName': 'Marcus Johnson',
        'trade': 'Plumber',
        'avgRating': 4.5,
        'reviewCount': 12,
      }
    };

    final gig = ServiceGig.fromJson(json);

    expect(gig.id, 'gig-123');
    expect(gig.title, 'Emergency Leak Repair');
    expect(gig.category, 'Plumbing');
    expect(gig.price, '\$120.00');
    expect(gig.priceType, 'Flat Rate');
    expect(gig.workerName, 'Marcus Johnson');
    expect(gig.workerAvatar, 'MJ');
    expect(gig.workerRating, 4.5);
    expect(gig.reviewCount, 12);
    expect(gig.photoUrls.length, 1);
    expect(gig.photoUrls.first, contains('cloudinary'));
  });

  test('ServiceGig.fromJson defaults workerRating to 0.0 when the worker has no reviews', () {
    final json = {
      'id': 'gig-123',
      'workerId': 'worker-456',
      'title': 'Emergency Leak Repair',
      'description': 'Kitchen and bathroom leak repair',
      'price': '120.00',
      'category': {'id': 'cat-789', 'name': 'Plumbing'},
      'worker': {'id': 'worker-456', 'fullName': 'Marcus Johnson', 'avgRating': null, 'reviewCount': 0},
    };

    final gig = ServiceGig.fromJson(json);

    expect(gig.workerRating, 0.0);
    expect(gig.reviewCount, 0);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd mobile && flutter test test/services/gig_service_test.dart`
Expected: FAIL — `gig.workerRating`/`gig.reviewCount` are `0.0`/`0` (hardcoded) regardless of the `4.5`/`12` in the fixture.

- [ ] **Step 3: Fix `ServiceGig.fromJson`**

In `mobile/lib/models/models.dart`, change:

```dart
      workerRating: 0.0,
      reviewCount: 0,
```

to:

```dart
      workerRating: (workerObj?['avgRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: workerObj?['reviewCount'] as int? ?? 0,
```

- [ ] **Step 4: Run `flutter analyze` and the test**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/services/gig_service_test.dart`
Expected: PASS (both tests).

- [ ] **Step 5: Fix the 5 call sites in `explore_screen.dart`**

Site 1 — `_GigCard._pro` getter (currently lines 1042-1054), change:

```dart
  Pro get _pro => Pro(
        id: gig.workerId,
        name: gig.workerName,
        initials: gig.workerAvatar,
        gradient: SL.avatarTeal,
        trade: gig.category,
        rating: MockData.getWorkerRatingFormatted(gig.workerName),
        reviews: '${MockData.getWorkerReviewCount(gig.workerName)} reviews',
        distance: '2.5 mi',
        response: gig.turnaround,
        price: gig.price,
        bio: gig.workerBio,
      );
```

to:

```dart
  Pro get _pro => Pro(
        id: gig.workerId,
        name: gig.workerName,
        initials: gig.workerAvatar,
        gradient: SL.avatarTeal,
        trade: gig.category,
        rating: gig.workerRating.toStringAsFixed(1),
        reviews: '${gig.reviewCount} reviews',
        distance: '2.5 mi',
        response: gig.turnaround,
        price: gig.price,
        bio: gig.workerBio,
      );
```

Site 2 — gig card body (currently lines 1129-1136), change:

```dart
                    Text('${MockData.getWorkerRatingFormatted(gig.workerName)} (${MockData.getWorkerReviewCount(gig.workerName)})',
                        style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.ink)),
```

to:

```dart
                    Text('${gig.workerRating.toStringAsFixed(1)} (${gig.reviewCount})',
                        style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.ink)),
```

Site 3 — gig detail sheet header (currently lines 1405-1409 by direct-read numbering / 1406-1409 by whole-file-grep numbering — locate by the surrounding `Client Ratings`-adjacent star icon at size 15, distinct from site 6's size-16 icon in a different file), change:

```dart
                                    Text(MockData.getWorkerRatingFormatted(gig.workerName),
                                        style: SL.manrope(13, weight: FontWeight.w800, color: SL.ink)),
                                    const SizedBox(width: 4),
                                    Text('(${MockData.getWorkerReviewCount(gig.workerName)} reviews)',
                                        style: SL.manrope(12, color: SL.muted)),
```

to:

```dart
                                    Text(gig.workerRating.toStringAsFixed(1),
                                        style: SL.manrope(13, weight: FontWeight.w800, color: SL.ink)),
                                    const SizedBox(width: 4),
                                    Text('(${gig.reviewCount} reviews)',
                                        style: SL.manrope(12, color: SL.muted)),
```

Site 4 — "View Full Worker Profile" `Pro(...)` construction (currently lines 1421-1437), change:

```dart
                          context.read<CatalogController>().view(Pro(
                            name: gig.workerName,
                            initials: gig.workerAvatar,
                            gradient: SL.avatarTeal,
                            trade: gig.category,
                            rating: MockData.getWorkerRatingFormatted(gig.workerName),
                            reviews: '${MockData.getWorkerReviewCount(gig.workerName)} reviews',
                            distance: '2.5 mi',
                            response: gig.turnaround,
                            price: gig.price,
                            bio: gig.workerBio,
                          ));
```

to (also adds the previously-missing `id:` — without it, favouriting from this exact navigation path couldn't match by id against `CatalogController`'s Task 2 id-keyed favourites):

```dart
                          context.read<CatalogController>().view(Pro(
                            id: gig.workerId,
                            name: gig.workerName,
                            initials: gig.workerAvatar,
                            gradient: SL.avatarTeal,
                            trade: gig.category,
                            rating: gig.workerRating.toStringAsFixed(1),
                            reviews: '${gig.reviewCount} reviews',
                            distance: '2.5 mi',
                            response: gig.turnaround,
                            price: gig.price,
                            bio: gig.workerBio,
                          ));
```

Site 5 — booking-start `Pro(...)` construction (currently lines 1484-1500), change:

```dart
                    bookingCtl.startFor(Pro(
                      id: gig.workerId,
                      name: gig.workerName,
                      initials: gig.workerAvatar,
                      gradient: SL.avatarTeal,
                      trade: gig.category,
                      rating: MockData.getWorkerRatingFormatted(gig.workerName),
                      reviews: '${MockData.getWorkerReviewCount(gig.workerName)} reviews',
                      distance: '2.5 mi',
                      response: gig.turnaround,
                      price: gig.price,
                      bio: gig.workerBio,
                    ));
```

to:

```dart
                    bookingCtl.startFor(Pro(
                      id: gig.workerId,
                      name: gig.workerName,
                      initials: gig.workerAvatar,
                      gradient: SL.avatarTeal,
                      trade: gig.category,
                      rating: gig.workerRating.toStringAsFixed(1),
                      reviews: '${gig.reviewCount} reviews',
                      distance: '2.5 mi',
                      response: gig.turnaround,
                      price: gig.price,
                      bio: gig.workerBio,
                    ));
```

- [ ] **Step 6: Fix the rating badge in `worker_gig_details_screen.dart`**

Locate the "Client Ratings & Reviews" section's rating badge (per plan-writing research, around line 341, the `Icon(Icons.star_rounded, size: 16, ...)` immediately preceding it — size 16 distinguishes this from `explore_screen.dart`'s size-15/14/11 star icons). Change:

```dart
                                    Text('${MockData.getWorkerRatingFormatted(gig.workerName, loggedInWorkerName: proName)} ★',
                                        style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
```

to:

```dart
                                    Text('${gig.workerRating.toStringAsFixed(1)} ★',
                                        style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
```

Leave the `gigReviews`/review-card list below this badge untouched — that's Task 7/8's job (see the task's opening note). If `flutter analyze` flags `proName` as now-unused after this one-line change, do NOT remove it — it's still read by `gigReviews`' filter logic in the untouched code below.

- [ ] **Step 7: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 3 (plus this task's 2 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap. If any existing `explore_screen_test.dart` test asserts on a specific mock rating string appearing on screen (e.g. a hardcoded `'4.9'` from `MockData.mockGigs`), that assertion may now need to match whatever `MockData.mockGigs`' own fixture `ServiceGig` objects carry as their `workerRating` (check the fixture — it likely already sets a non-zero value directly on the `ServiceGig` constructor, unaffected by this task's `fromJson` change) rather than a value derived from the now-removed `MockData.getWorkerRatingFormatted` calls.

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/screens/client/explore_screen.dart mobile/lib/screens/worker/worker_gig_details_screen.dart mobile/test/services/gig_service_test.dart
git commit -m "feat: wire ServiceGig's rating fields and every gig-card rating display to real data"
```

---

## Task 6: Wire the 3 worker's-own-rating displays via `WorkerProfileController`

**Files:**
- Modify: `mobile/lib/state/app_state.dart` (`WorkerProfileController` — add own-profile loading; also fixes the adjacent stale doc comment on `ChatController`, flagged twice previously and never yet fixed)
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart` (1 site)
- Modify: `mobile/lib/screens/worker/worker_profile_screen.dart` (1 site)
- Modify: `mobile/lib/screens/worker/worker_dashboard_screen.dart` (1 site)
- Test: `mobile/test/state/worker_profile_controller_test.dart` (create)

**Interfaces:**
- Consumes: `CatalogService.fetchProProfile` (existing method, already correct — not modified by Task 1, which only touched `fetchProsFromApi`/`fetchFavourites`/`addFavourite`/`Pro.fromJson`).
- Produces: `WorkerProfileController.ownProfile → Pro?`, `isLoadingOwnProfile → bool`, `Future<void> loadOwnProfile(String userId)` (idempotent while a load is in flight — safe to call from `build()` on every rebuild, same shape as Task 3's `ensureBrowseProsLoaded`). `WorkerProfileController.headline`/`bio`/`avatarBytes`/`update()`/`updateAvatar()` are unchanged — those remain the known-fake, backend-unsupported bio-editing state (`PATCH /api/workers/profile` doesn't exist; out of scope per the design doc).

- [ ] **Step 1: Write the failing test**

Create `mobile/test/state/worker_profile_controller_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/data/mock_data.dart';
import 'package:servlocal/services/catalog_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

class FakeCatalogService extends CatalogService {
  Pro? profileToReturn;
  String? lastRequestedUserId;

  @override
  Future<Pro?> fetchProProfile(String userId) async {
    lastRequestedUserId = userId;
    return profileToReturn;
  }
}

void main() {
  test('loadOwnProfile fetches and stores the profile for the given userId', () async {
    final service = FakeCatalogService()
      ..profileToReturn = Pro(
        id: 'w1',
        name: 'Marcus Johnson',
        initials: 'MJ',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '4.8',
        reviews: '23 reviews',
        distance: '2.5 mi',
        response: '< 15 min',
        price: r'$80',
        bio: 'Licensed plumber',
      );
    final controller = WorkerProfileController(catalogService: service);

    await controller.loadOwnProfile('w1');

    expect(service.lastRequestedUserId, 'w1');
    expect(controller.ownProfile?.rating, '4.8');
    expect(controller.ownProfile?.reviews, '23 reviews');
    expect(controller.isLoadingOwnProfile, isFalse);
  });

  test('loadOwnProfile is a no-op for an empty userId', () async {
    final service = FakeCatalogService();
    final controller = WorkerProfileController(catalogService: service);

    await controller.loadOwnProfile('');

    expect(service.lastRequestedUserId, isNull);
    expect(controller.ownProfile, isNull);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd mobile && flutter test test/state/worker_profile_controller_test.dart`
Expected: FAIL — `WorkerProfileController` has no constructor accepting `catalogService`, no `ownProfile`/`isLoadingOwnProfile`/`loadOwnProfile`.

- [ ] **Step 3: Add own-profile loading to `WorkerProfileController`, and fix the adjacent stale doc comment**

In `mobile/lib/state/app_state.dart`, change:

```dart
class WorkerProfileController extends ChangeNotifier {
  String headline = 'Master Plumber';
  String bio =
      '10+ years fixing pipes across the Bay Area. Emergency repairs, remodels and water-heater installs. '
      'Licensed & fully insured — every job guaranteed.';
  Uint8List? avatarBytes;

  void update({required String headline, required String bio}) {
    this.headline = headline;
    this.bio = bio;
    notifyListeners();
  }

  void updateAvatar(Uint8List bytes) {
    avatarBytes = bytes;
    notifyListeners();
  }
}

/// Chat conversations keyed by the pro's name. Each thread is ONE shared
/// conversation (mirroring how [BookingController] holds one shared list of
/// bookings) — the client screen and the worker screen render the same
/// [ChatItem]s, just flipping which side reads as "mine". Quotes and
/// appointments are composed from the chat itself and, once accepted, become
/// a real confirmed booking via [BookingController.confirmFromChat].
class ChatController extends ChangeNotifier {
```

to:

```dart
class WorkerProfileController extends ChangeNotifier {
  final CatalogService _catalogService;

  WorkerProfileController({CatalogService? catalogService})
      : _catalogService = catalogService ?? CatalogService();

  String headline = 'Master Plumber';
  String bio =
      '10+ years fixing pipes across the Bay Area. Emergency repairs, remodels and water-heater installs. '
      'Licensed & fully insured — every job guaranteed.';
  Uint8List? avatarBytes;
  Pro? ownProfile;
  bool isLoadingOwnProfile = false;

  void update({required String headline, required String bio}) {
    this.headline = headline;
    this.bio = bio;
    notifyListeners();
  }

  void updateAvatar(Uint8List bytes) {
    avatarBytes = bytes;
    notifyListeners();
  }

  /// Idempotent while a load is in flight — safe to call from build() on
  /// every rebuild.
  Future<void> loadOwnProfile(String userId) async {
    if (userId.isEmpty || isLoadingOwnProfile) return;
    isLoadingOwnProfile = true;
    notifyListeners();
    try {
      ownProfile = await _catalogService.fetchProProfile(userId);
    } finally {
      isLoadingOwnProfile = false;
      notifyListeners();
    }
  }
}

/// Real-backed chat: resolves one conversation per [otherUserId] via
/// [ChatService.startConversation], loads/sends messages and quotes through
/// [ChatService]/[QuoteService], and re-fetches after each mutation
/// (fetch-on-action, no polling). See chat_screen.dart for the UI.
class ChatController extends ChangeNotifier {
```

(The doc-comment fix is a pure text change — it does not touch any code above the `class ChatController` line, and `ChatController`'s own body is untouched by this task.)

- [ ] **Step 4: Run `flutter analyze` and the test**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/state/worker_profile_controller_test.dart`
Expected: PASS (both tests).

- [ ] **Step 5: Wire `services_pricing_screen.dart`**

This screen already has an `initState` (lines 36-44). Change:

```dart
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GigController>().loadMyGigs();
        context.read<BookingController>().loadBookings();
      }
    });
  }
```

to:

```dart
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GigController>().loadMyGigs();
        context.read<BookingController>().loadBookings();
        final userId = context.read<SessionState>().user?.id ?? '';
        context.read<WorkerProfileController>().loadOwnProfile(userId);
      }
    });
  }
```

Then change:

```dart
                  value: '${MockData.getWorkerRatingFormatted(Provider.of<SessionState?>(context)?.user?.name ?? 'Ali')} ★',
```

to:

```dart
                  value: '${context.watch<WorkerProfileController>().ownProfile?.rating ?? '5.0'} ★',
```

- [ ] **Step 6: Wire `worker_profile_screen.dart`**

This screen is a `StatelessWidget`. At the top of `build()` (currently line 17, `Widget build(BuildContext context) {`), add the same guarded-postFrameCallback pattern used for `home_screen.dart` in Task 3 — change:

```dart
  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final sessionState = context.watch<SessionState>();
    final user = sessionState.user;
```

to:

```dart
  @override
  Widget build(BuildContext context) {
    final draft = context.read<SignupController>().draft;
    final sessionState = context.watch<SessionState>();
    final user = sessionState.user;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.read<WorkerProfileController>().loadOwnProfile(user?.id ?? '');
    });
```

Then change:

```dart
                            Text('${MockData.getWorkerRatingFormatted(name)} · ${MockData.getWorkerReviewCount(name)} reviews',
```

to:

```dart
                            Text('${context.watch<WorkerProfileController>().ownProfile?.rating ?? '5.0'} · ${context.watch<WorkerProfileController>().ownProfile?.reviews ?? '0 reviews'}',
```

- [ ] **Step 7: Wire `worker_dashboard_screen.dart`**

This screen has no `initState` yet. Change:

```dart
class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  bool _available = true;

  @override
  Widget build(BuildContext context) {
```

to:

```dart
class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  bool _available = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final userId = context.read<SessionState>().user?.id ?? '';
        context.read<WorkerProfileController>().loadOwnProfile(userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
```

Then change:

```dart
                    TextSpan(text: ' ${MockData.getWorkerRatingFormatted(name)} (${MockData.getWorkerReviewCount(name)})'),
```

to (extracting just the digits from `Pro.reviews`'s `"N reviews"` format to preserve the original `"rating (N)"` display exactly, rather than switching to `"rating (N reviews)"`):

```dart
                    TextSpan(text:
                        ' ${context.watch<WorkerProfileController>().ownProfile?.rating ?? '5.0'} (${context.watch<WorkerProfileController>().ownProfile?.reviews.replaceAll(RegExp(r'[^\d]'), '') ?? '0'})'),
```

- [ ] **Step 8: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues. If `Provider`'s import becomes unused in `services_pricing_screen.dart` (it was only used for the removed `Provider.of<SessionState?>(context)` call at this one site), check whether `Provider.of`/`context.watch`/`context.read` are still used elsewhere in that file before removing the import — they almost certainly are (this file already uses `context.read<GigController>()` etc.), so the import should stay.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 5 (plus this task's 2 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap.

- [ ] **Step 9: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/worker/worker_profile_screen.dart mobile/lib/screens/worker/worker_dashboard_screen.dart mobile/test/state/worker_profile_controller_test.dart
git commit -m "feat: wire worker's-own-rating display via WorkerProfileController.loadOwnProfile"
```

---

## Task 7: Add `ConversationSummary` model and inbox-list state to `ChatController`

**Files:**
- Modify: `mobile/lib/models/models.dart` (add `ConversationSummary`, after `ChatItem`)
- Modify: `mobile/lib/state/app_state.dart` (`ChatController` — add inbox state)
- Test: `mobile/test/models_test.dart` (extend), `mobile/test/state/chat_controller_test.dart` (extend)

**Interfaces:**
- Consumes: `ChatService.getConversations() → Future<List<Map<String, dynamic>>>` (existing, `mobile/lib/services/chat_service.dart:16-22` — already correct, currently unused).
- Produces: `ConversationSummary.fromJson(Map<String, dynamic>)`, fields `id`, `otherUserId`, `name`, `initials`, `trade`, `avatarUrl`, `preview`, `time`, `unreadCount`. `ChatController.conversations → List<ConversationSummary>`, `isLoadingInbox → bool`, `hasLoadedInbox → bool`, `Future<void> loadInbox()`. Task 8 (`messages_screen.dart` rewrite) consumes all of these by exact name.

- [ ] **Step 1: Write the failing tests**

Add to `mobile/test/models_test.dart` (new top-level `group`, anywhere after the existing groups):

```dart
  group('ConversationSummary.fromJson', () {
    test('maps otherParticipant and a text lastMessage', () {
      final summary = ConversationSummary.fromJson({
        'id': 'conv-1',
        'otherParticipant': {'id': 'worker-1', 'fullName': 'Sarah Chen', 'avatarUrl': null, 'trade': 'Electrician'},
        'lastMessage': {
          'content': 'Sounds good, see you then',
          'imageUrl': null,
          'jobOffer': null,
          'appointmentRequest': null,
          'quote': null,
          'senderId': 'worker-1',
          'createdAt': '2026-08-13T14:05:00.000Z',
        },
        'unreadCount': 2,
      });

      expect(summary.id, 'conv-1');
      expect(summary.otherUserId, 'worker-1');
      expect(summary.name, 'Sarah Chen');
      expect(summary.initials, 'SC');
      expect(summary.trade, 'Electrician');
      expect(summary.preview, 'Sounds good, see you then');
      expect(summary.unreadCount, 2);
    });

    test('shows a placeholder preview for quote/offer/appointment/image last messages', () {
      final quote = ConversationSummary.fromJson({
        'id': 'c1',
        'otherParticipant': {'id': 'w1', 'fullName': 'A B'},
        'lastMessage': {'quote': {'id': 'q1'}, 'senderId': 'w1', 'createdAt': '2026-08-13T00:00:00.000Z'},
      });
      expect(quote.preview, 'Sent a quote');

      final offer = ConversationSummary.fromJson({
        'id': 'c2',
        'otherParticipant': {'id': 'w1', 'fullName': 'A B'},
        'lastMessage': {'jobOffer': {'id': 'o1'}, 'senderId': 'w1', 'createdAt': '2026-08-13T00:00:00.000Z'},
      });
      expect(offer.preview, 'Sent an offer');

      final appointment = ConversationSummary.fromJson({
        'id': 'c3',
        'otherParticipant': {'id': 'w1', 'fullName': 'A B'},
        'lastMessage': {'appointmentRequest': {'id': 'a1'}, 'senderId': 'w1', 'createdAt': '2026-08-13T00:00:00.000Z'},
      });
      expect(appointment.preview, 'Proposed an appointment');

      final image = ConversationSummary.fromJson({
        'id': 'c4',
        'otherParticipant': {'id': 'w1', 'fullName': 'A B'},
        'lastMessage': {'imageUrl': 'https://example.com/x.jpg', 'senderId': 'w1', 'createdAt': '2026-08-13T00:00:00.000Z'},
      });
      expect(image.preview, 'Sent a photo');
    });

    test('shows a fallback preview when there is no lastMessage yet', () {
      final summary = ConversationSummary.fromJson({
        'id': 'conv-2',
        'otherParticipant': {'id': 'worker-2', 'fullName': 'Marcus Johnson'},
        'lastMessage': null,
        'unreadCount': 0,
      });

      expect(summary.preview, 'No messages yet');
      expect(summary.unreadCount, 0);
    });
  });
```

Add to `mobile/test/state/chat_controller_test.dart`, extend `FakeChatService` (change its class body) — change:

```dart
class FakeChatService extends ChatService {
  FakeChatService({this.conversationId = 'conv-1', this.messages = const []});
  final String conversationId;
  final List<ChatItem> messages;
  int getMessagesCallCount = 0;

  @override
  Future<String> startConversation(String otherUserId) async => conversationId;
```

to:

```dart
class FakeChatService extends ChatService {
  FakeChatService({this.conversationId = 'conv-1', this.messages = const [], this.conversationsToReturn = const []});
  final String conversationId;
  final List<ChatItem> messages;
  final List<Map<String, dynamic>> conversationsToReturn;
  int getMessagesCallCount = 0;

  @override
  Future<List<Map<String, dynamic>>> getConversations() async => conversationsToReturn;

  @override
  Future<String> startConversation(String otherUserId) async => conversationId;
```

Then add, inside `main()`, after the existing tests:

```dart
  test('loadInbox populates conversations from ChatService.getConversations', () async {
    final chatService = FakeChatService(conversationsToReturn: [
      {
        'id': 'conv-9',
        'otherParticipant': {'id': 'worker-9', 'fullName': 'Elena Rodriguez'},
        'lastMessage': null,
        'unreadCount': 1,
      },
    ]);
    final chat = ChatController(chatService: chatService, quoteService: FakeQuoteService());

    await chat.loadInbox();

    expect(chat.conversations.length, 1);
    expect(chat.conversations.first.name, 'Elena Rodriguez');
    expect(chat.hasLoadedInbox, isTrue);
    expect(chat.isLoadingInbox, isFalse);
  });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/models_test.dart test/state/chat_controller_test.dart`
Expected: FAIL — `ConversationSummary` doesn't exist; `ChatController` has no `conversations`/`isLoadingInbox`/`hasLoadedInbox`/`loadInbox`; `FakeChatService` doesn't override `getConversations` yet (compile errors) until Step 3 lands.

- [ ] **Step 3: Add `ConversationSummary` to `models.dart`**

In `mobile/lib/models/models.dart`, immediately after the closing `}` of the `ChatItem` class (currently ending `bool get closed => quoteStatus == 'DECLINED' || quoteStatus == 'SUPERSEDED';\n}`), add:

```dart

/// One row in the conversations inbox, mapped from `GET /api/conversations`
/// (see ChatService.getConversations). [preview] collapses the last
/// message's real shape (text/image/quote/job-offer/appointment-request)
/// into one display line, using the same placeholder copy
/// ChatService._toChatItem already uses for quote-less structured messages.
class ConversationSummary {
  ConversationSummary({
    required this.id,
    required this.otherUserId,
    required this.name,
    required this.initials,
    required this.trade,
    this.avatarUrl,
    required this.preview,
    required this.time,
    this.unreadCount = 0,
  });

  factory ConversationSummary.fromJson(Map<String, dynamic> json) {
    final other = json['otherParticipant'] as Map<String, dynamic>? ?? {};
    final name = other['fullName'] as String? ?? 'User';
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? 'U'
        : (parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase());

    final lastMessage = json['lastMessage'] as Map<String, dynamic>?;
    final createdAt = lastMessage?['createdAt'] as String?;
    final timeStr = (createdAt != null && createdAt.length >= 16) ? createdAt.substring(11, 16) : '';

    String preview = 'No messages yet';
    if (lastMessage != null) {
      if (lastMessage['quote'] != null) {
        preview = 'Sent a quote';
      } else if (lastMessage['jobOffer'] != null) {
        preview = 'Sent an offer';
      } else if (lastMessage['appointmentRequest'] != null) {
        preview = 'Proposed an appointment';
      } else if (lastMessage['imageUrl'] != null) {
        preview = 'Sent a photo';
      } else {
        preview = lastMessage['content'] as String? ?? '';
      }
    }

    return ConversationSummary(
      id: json['id'] as String? ?? '',
      otherUserId: other['id'] as String? ?? '',
      name: name,
      initials: initials,
      trade: other['trade'] as String? ?? '',
      avatarUrl: other['avatarUrl'] as String?,
      preview: preview,
      time: timeStr,
      unreadCount: json['unreadCount'] as int? ?? 0,
    );
  }

  final String id;
  final String otherUserId;
  final String name;
  final String initials;
  final String trade;
  final String? avatarUrl;
  final String preview;
  final String time;
  final int unreadCount;
}
```

- [ ] **Step 4: Add inbox state to `ChatController`**

In `mobile/lib/state/app_state.dart`, inside the `ChatController` class, add these fields and method (place after the existing `errorMessage` field, before `List<ChatItem> get items`):

```dart
  List<ConversationSummary> _conversations = [];
  bool isLoadingInbox = false;
  bool hasLoadedInbox = false;

  List<ConversationSummary> get conversations => List.unmodifiable(_conversations);

  Future<void> loadInbox() async {
    isLoadingInbox = true;
    notifyListeners();
    try {
      final raw = await _chatService.getConversations();
      _conversations = raw.map(ConversationSummary.fromJson).toList();
      hasLoadedInbox = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoadingInbox = false;
      notifyListeners();
    }
  }
```

- [ ] **Step 5: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/models_test.dart test/state/chat_controller_test.dart`
Expected: PASS (all tests, existing and new).

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/state/app_state.dart mobile/test/models_test.dart mobile/test/state/chat_controller_test.dart
git commit -m "feat: add ConversationSummary model and ChatController.loadInbox for the messages inbox"
```

---

## Task 8: Rewrite `messages_screen.dart` onto the real inbox

**Files:**
- Modify: `mobile/lib/screens/client/messages_screen.dart`
- Test: `mobile/test/screens/client/messages_screen_test.dart` (create — none exists)

**Interfaces:**
- Consumes: `ChatController.conversations`/`isLoadingInbox`/`hasLoadedInbox`/`loadInbox()` from Task 7; `Routes.chat`'s `{otherUserId, partnerName, partnerTrade}` argument shape (established in the Phase 1 mobile plan).
- Produces: nothing new — this is the last consumer of the old mock `ChatThread`-based inbox.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/screens/client/messages_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/screens/client/messages_screen.dart';
import 'package:servlocal/services/chat_service.dart';
import 'package:servlocal/state/app_state.dart';

class FakeChatService extends ChatService {
  FakeChatService(this.conversationsToReturn);
  final List<Map<String, dynamic>> conversationsToReturn;

  @override
  Future<List<Map<String, dynamic>>> getConversations() async => conversationsToReturn;
}

Widget _buildTestWidget(ChatController chat) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionState()),
      ChangeNotifierProvider<ChatController>.value(value: chat),
    ],
    child: const MaterialApp(home: MessagesScreen()),
  );
}

void main() {
  testWidgets('loads the inbox on open and shows each conversation row', (tester) async {
    final chatService = FakeChatService([
      {
        'id': 'conv-1',
        'otherParticipant': {'id': 'worker-1', 'fullName': 'Sarah Chen', 'trade': 'Electrician'},
        'lastMessage': {'content': 'See you at 2pm', 'senderId': 'worker-1', 'createdAt': '2026-08-13T14:00:00.000Z'},
        'unreadCount': 1,
      },
    ]);
    final chat = ChatController(chatService: chatService);

    await tester.pumpWidget(_buildTestWidget(chat));
    await tester.pumpAndSettle();

    expect(find.text('Sarah Chen'), findsOneWidget);
    expect(find.text('See you at 2pm'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no conversations', (tester) async {
    final chat = ChatController(chatService: FakeChatService(const []));

    await tester.pumpWidget(_buildTestWidget(chat));
    await tester.pumpAndSettle();

    expect(find.text('No conversations found'), findsOneWidget);
  });

  testWidgets('tapping a conversation navigates to chat with otherUserId/partnerName/partnerTrade', (tester) async {
    final chatService = FakeChatService([
      {
        'id': 'conv-1',
        'otherParticipant': {'id': 'worker-1', 'fullName': 'Sarah Chen', 'trade': 'Electrician'},
        'lastMessage': null,
        'unreadCount': 0,
      },
    ]);
    final chat = ChatController(chatService: chatService);
    Object? capturedArgs;

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionState()),
        ChangeNotifierProvider<ChatController>.value(value: chat),
      ],
      child: MaterialApp(
        home: const MessagesScreen(),
        onGenerateRoute: (settings) {
          if (settings.name == '/chat') {
            capturedArgs = settings.arguments;
          }
          return MaterialPageRoute(settings: settings, builder: (_) => const SizedBox());
        },
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sarah Chen'));
    await tester.pumpAndSettle();

    expect(capturedArgs, {'otherUserId': 'worker-1', 'partnerName': 'Sarah Chen', 'partnerTrade': 'Electrician'});
  });

  testWidgets('there is no Bookings tab', (tester) async {
    final chat = ChatController(chatService: FakeChatService(const []));

    await tester.pumpWidget(_buildTestWidget(chat));
    await tester.pumpAndSettle();

    expect(find.textContaining('Bookings'), findsNothing);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd mobile && flutter test test/screens/client/messages_screen_test.dart`
Expected: FAIL — the screen still reads `MockData.clientThreads`/`chatThreads`, never calls `ChatController.loadInbox()`, still navigates with `{'partner': ...}`, and still has a "Bookings" tab.

- [ ] **Step 3: Rewrite `messages_screen.dart`**

Replace the entire content of `mobile/lib/screens/client/messages_screen.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// G — Messages Inbox (interactive tabs + live search). Role-aware: clients
/// see their pro conversations, pros (workers) see their client conversations
/// — same screen, same real inbox (ChatController.conversations already
/// reflects only the viewer's own conversations, so no separate filtering by
/// role is needed here beyond which bottom nav renders).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  int _tab = 0;
  bool _searching = false;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChatController>().loadInbox();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<ConversationSummary> _filtered(List<ConversationSummary> all) {
    var list = switch (_tab) {
      1 => all.where((c) => c.unreadCount > 0).toList(),
      _ => all,
    };
    final q = _query.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((c) =>
              c.name.toLowerCase().contains(q) ||
              c.trade.toLowerCase().contains(q) ||
              c.preview.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _query.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final chat = context.watch<ChatController>();
    final all = chat.conversations;
    final shown = _filtered(all);
    final unreadCount = all.where((c) => c.unreadCount > 0).length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.headerGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  padding:
                      EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Messages',
                                style: SL.sora(21, color: Colors.white, spacing: -.4)),
                          ),
                          Semantics(
                            button: true,
                            label: _searching ? 'Close search' : 'Search conversations',
                            child: GestureDetector(
                              onTap: _toggleSearch,
                              child: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: _searching ? .26 : .14),
                                ),
                                child: Icon(_searching ? Icons.close_rounded : Icons.search_rounded,
                                    size: 17, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_searching)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded, size: 16, color: Colors.white70),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _query,
                                  autofocus: true,
                                  onChanged: (_) => setState(() {}),
                                  cursorColor: Colors.white,
                                  style:
                                      SL.manrope(13.5, weight: FontWeight.w600, color: Colors.white),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    hintText: isPro ? 'Search clients…' : 'Search pros…',
                                    hintStyle:
                                        SL.manrope(13.5, color: Colors.white.withValues(alpha: .65)),
                                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                                  ),
                                ),
                              ),
                              if (_query.text.isNotEmpty)
                                GestureDetector(
                                  onTap: () => setState(() => _query.clear()),
                                  child:
                                      const Icon(Icons.cancel_rounded, size: 16, color: Colors.white70),
                                ),
                            ],
                          ),
                        )
                      else
                        Row(
                          children: [
                            SLHeaderPill('All',
                                selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
                            const SizedBox(width: 8),
                            SLHeaderPill('Unread $unreadCount',
                                selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
                          ],
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: chat.isLoadingInbox && !chat.hasLoadedInbox
                      ? const Center(child: CircularProgressIndicator(color: SL.teal))
                      : shown.isEmpty
                          ? SLEmptyState(
                              icon: Icons.search_off_rounded,
                              title: 'No conversations found',
                              subtitle: _query.text.trim().isEmpty
                                  ? 'New messages will show up here.'
                                  : 'Try a different name or keyword.',
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: SL.cardShadow,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < shown.length; i++)
                                        _ConversationRow(
                                          conversation: shown[i],
                                          isPro: isPro,
                                          divider: i != shown.length - 1,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                ),
              ],
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: isPro
                  ? const WorkerNavBar(active: WorkerTab.chats)
                  : const ClientNavBar(active: ClientTab.chats),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation, required this.isPro, required this.divider});
  final ConversationSummary conversation;
  final bool isPro;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.pushNamed(context, Routes.chat, arguments: {
        'otherUserId': conversation.otherUserId,
        'partnerName': conversation.name,
        'partnerTrade': conversation.trade,
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
        ),
        child: Row(
          children: [
            SLAvatar(conversation.initials, gradient: isPro ? SL.avatarTeal : SL.avatarOrange, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(conversation.name,
                            style: SL.manrope(14, weight: FontWeight.w800),
                            overflow: TextOverflow.ellipsis),
                      ),
                      Text(conversation.time, style: SL.manrope(11, color: SL.hint)),
                    ],
                  ),
                  const SizedBox(height: 1),
                  if (conversation.trade.isNotEmpty) ...[
                    Text(conversation.trade,
                        style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    conversation.preview,
                    overflow: TextOverflow.ellipsis,
                    style: SL.manrope(12.5,
                        weight: conversation.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500,
                        color: conversation.unreadCount > 0 ? SL.ink : SL.hint),
                  ),
                ],
              ),
            ),
            if (conversation.unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
                child: Text('${conversation.unreadCount}',
                    style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
```

(This drops the "Bookings" `SLHeaderPill`/`_tab == 2` filter case and the `online`-dot `Stack`/`Positioned` avatar decoration entirely — both approved cuts, not accidental omissions. `MockData`/`ChatThread` are no longer imported or referenced anywhere in this file.)

- [ ] **Step 4: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/screens/client/messages_screen_test.dart`
Expected: PASS (all 4 tests).

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 7 (plus this task's 4 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/client/messages_screen.dart mobile/test/screens/client/messages_screen_test.dart
git commit -m "feat: rewrite messages inbox onto the real ChatController.loadInbox data"
```

---

## Task 9: Add `ReviewService.getClientReviews`, `Review.fromJson`, and delete the mock-array review inserts

**Scope note found during planning:** `ReviewService`'s two existing methods (`submitReview`, `getWorkerReviews`) are `static` with a `static final ApiClient _api = ApiClient()` field — the only service in this codebase built that way (every other service uses the `final ApiClient _api; Service({ApiClient? api})` constructor-injection pattern this plan's Global Constraints require for new/changed methods). Since `ReviewService` is confirmed **completely uncalled** anywhere in `mobile/lib` today (no existing call sites to break), this task converts the whole class to the standard instance pattern rather than leaving one method static and two instance-based, which would be an incoherent class shape. `submitReview`'s *behavior* doesn't change, only its calling convention.

**Files:**
- Modify: `mobile/lib/services/review_service.dart` (convert to instance pattern, add `getClientReviews`, add pagination params)
- Modify: `mobile/lib/data/mock_data.dart` (`Review` — add `.fromJson` factory)
- Modify: `mobile/lib/state/app_state.dart` (`BookingController.workerComplete`, `submitClientReview` — delete mock-array inserts)
- Test: `mobile/test/services/review_service_test.dart` (create — none exists)

**Interfaces:**
- Consumes: `ApiClient.get`/`post` (existing).
- Produces: `ReviewService({ApiClient? api})`, `Future<Map<String, dynamic>?> submitReview(...)` (unchanged behavior, now an instance method), `Future<List<Review>> getWorkerReviews(String workerId, {int page = 1, int limit = 20})`, `Future<List<Review>> getClientReviews(String clientId, {int page = 1, int limit = 20})`. `Review.fromJson(Map<String, dynamic>, {required bool targetWasWorker})`. Task 10 (`reviews_screen.dart`) consumes `getWorkerReviews`; Task 11 (`displayClientRating`) consumes `getClientReviews`.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/services/review_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/review_service.dart';

class FakeApiClient extends ApiClient {
  dynamic mockResponse;
  Object? thrownError;
  String? lastPath;
  FakeApiClient(this.mockResponse);

  @override
  Future<dynamic> get(String path) async {
    lastPath = path;
    if (thrownError != null) throw thrownError!;
    return mockResponse;
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    lastPath = path;
    if (thrownError != null) throw thrownError!;
    return mockResponse;
  }
}

void main() {
  group('getWorkerReviews', () {
    test('maps the reviews array into Review objects with targetWasWorker true', () async {
      final api = FakeApiClient({
        'reviews': [
          {'id': 'r1', 'rating': 5, 'tags': ['On time'], 'comment': 'Great job', 'createdAt': '2026-08-01T10:00:00.000Z', 'author': {'fullName': 'Jenna Torres'}},
        ],
        'page': 1,
        'limit': 20,
      });
      final service = ReviewService(api: api);

      final reviews = await service.getWorkerReviews('worker-1');

      expect(reviews.length, 1);
      expect(reviews.first.name, 'Jenna Torres');
      expect(reviews.first.rating, 5);
      expect(reviews.first.text, 'Great job');
      expect(reviews.first.targetWasWorker, isTrue);
      expect(api.lastPath, '/workers/worker-1/reviews?page=1&limit=20');
    });

    test('returns an empty list when the request throws', () async {
      final api = FakeApiClient(null)..thrownError = Exception('network error');
      final service = ReviewService(api: api);

      final reviews = await service.getWorkerReviews('worker-1');

      expect(reviews, isEmpty);
    });
  });

  group('getClientReviews', () {
    test('maps the reviews array into Review objects with targetWasWorker false', () async {
      final api = FakeApiClient({
        'reviews': [
          {'id': 'r2', 'rating': 4, 'tags': [], 'comment': 'Paid promptly', 'createdAt': '2026-08-02T10:00:00.000Z', 'worker': {'fullName': 'Marcus Johnson'}},
        ],
        'page': 1,
        'limit': 20,
      });
      final service = ReviewService(api: api);

      final reviews = await service.getClientReviews('client-1');

      expect(reviews.length, 1);
      expect(reviews.first.name, 'Marcus Johnson');
      expect(reviews.first.rating, 4);
      expect(reviews.first.targetWasWorker, isFalse);
      expect(api.lastPath, '/clients/client-1/reviews?page=1&limit=20');
    });
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd mobile && flutter test test/services/review_service_test.dart`
Expected: FAIL — `ReviewService(api: ...)` constructor doesn't exist yet (it's `static`), `getClientReviews` doesn't exist, `getWorkerReviews` returns raw maps not `Review` objects.

- [ ] **Step 3: Add `Review.fromJson`**

In `mobile/lib/data/mock_data.dart`, inside the `Review` class (currently lines 257-270), add a factory constructor. Change:

```dart
class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      {this.tags = const [], required this.workerName, this.targetWasWorker = true, this.clientName});
  final String name;
```

to:

```dart
class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      {this.tags = const [], required this.workerName, this.targetWasWorker = true, this.clientName});

  /// Maps a row from `GET /api/workers/:workerId/reviews` ([targetWasWorker]
  /// true, review author is under `json['author']`) or
  /// `GET /api/clients/:clientId/reviews` ([targetWasWorker] false, author is
  /// under `json['worker']`) into a display-ready [Review].
  factory Review.fromJson(Map<String, dynamic> json, {required bool targetWasWorker}) {
    final authorObj = (targetWasWorker ? json['author'] : json['worker']) as Map<String, dynamic>?;
    final authorName = authorObj?['fullName'] as String? ?? 'User';
    final parts = authorName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? 'U'
        : (parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase());
    final createdAt = DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal();
    final when = createdAt != null ? '${createdAt.month}/${createdAt.day}/${createdAt.year}' : '';

    return Review(
      authorName,
      initials,
      targetWasWorker ? SL.avatarOrange : SL.avatarTeal,
      json['rating'] as int? ?? 0,
      when,
      json['comment'] as String? ?? '',
      tags: (json['tags'] as List?)?.cast<String>() ?? const [],
      workerName: '',
      targetWasWorker: targetWasWorker,
    );
  }

  final String name;
```

- [ ] **Step 4: Rewrite `ReviewService`**

Replace the entire content of `mobile/lib/services/review_service.dart` with:

```dart
import '../data/mock_data.dart';
import 'api_client.dart';

class ReviewService {
  final ApiClient _api;

  ReviewService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<Map<String, dynamic>?> submitReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    try {
      final res = await _api.post('/bookings/$bookingId/review', {
        'rating': rating,
        'tags': tags,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      });
      return res as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<List<Review>> getWorkerReviews(String workerId, {int page = 1, int limit = 20}) async {
    try {
      final res = await _api.get('/workers/$workerId/reviews?page=$page&limit=$limit') as Map<String, dynamic>;
      final list = (res['reviews'] as List? ?? []).cast<Map<String, dynamic>>();
      return list.map((json) => Review.fromJson(json, targetWasWorker: true)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Review>> getClientReviews(String clientId, {int page = 1, int limit = 20}) async {
    try {
      final res = await _api.get('/clients/$clientId/reviews?page=$page&limit=$limit') as Map<String, dynamic>;
      final list = (res['reviews'] as List? ?? []).cast<Map<String, dynamic>>();
      return list.map((json) => Review.fromJson(json, targetWasWorker: false)).toList();
    } catch (_) {
      return [];
    }
  }
}
```

- [ ] **Step 5: Run `flutter analyze` and the tests**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/services/review_service_test.dart`
Expected: PASS (all 3 tests).

- [ ] **Step 6: Delete the mock-array inserts in `BookingController`**

In `mobile/lib/state/app_state.dart`, inside `workerComplete` (currently lines 726-760), change:

```dart
  void workerComplete(Booking b,
      {required double cashReceived, required int rating, required String note, List<String> tags = const []}) {
    b.cashReceived = cashReceived;
    b.workerRatingOfClient = rating;
    b.workerReviewNote = note;
    b.workerReviewed = true;
    if (b.status != BookingStatus.past) {
      b.status = b.reviewed ? BookingStatus.past : BookingStatus.awaitingClientReview;
    }
    MockData.reviews.insert(
      0,
      Review(
        b.pro.name,
        b.pro.initials,
        SL.avatarTeal,
        rating,
        'Just now',
        note,
        tags: tags,
        workerName: b.pro.name,
        targetWasWorker: false,
        clientName: b.clientName,
      ),
    );
    notifyListeners();
```

to:

```dart
  void workerComplete(Booking b,
      {required double cashReceived, required int rating, required String note, List<String> tags = const []}) {
    b.cashReceived = cashReceived;
    b.workerRatingOfClient = rating;
    b.workerReviewNote = note;
    b.workerReviewed = true;
    if (b.status != BookingStatus.past) {
      b.status = b.reviewed ? BookingStatus.past : BookingStatus.awaitingClientReview;
    }
    notifyListeners();
```

Then, inside `submitClientReview` (currently lines 762-814), change:

```dart
    final newReview = Review(
      cName,
      cInitials,
      SL.avatarOrange,
      rating,
      'Just now',
      comment ?? '',
      tags: tags,
      workerName: b.pro.name,
      targetWasWorker: true,
      clientName: cName,
    );

    final existsInMock = MockData.reviews.any((existing) =>
        existing.workerName == b.pro.name &&
        existing.clientName == cName &&
        existing.targetWasWorker == true &&
        existing.rating == rating &&
        existing.text == (comment ?? ''));
    if (!existsInMock) {
      MockData.reviews.insert(0, newReview);
    }

    notifyListeners();
```

to:

```dart
    notifyListeners();
```

(`cName`/`cInitials`, computed just above this block, become unused by this deletion in `submitClientReview` — leave their computation in place only if `flutter analyze` shows them still used elsewhere in the method; if `flutter analyze` flags them as unused after this change, remove their now-dead computation lines too, since they were purely inputs to the deleted `Review(...)` construction.)

- [ ] **Step 7: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 8 (plus this task's 3 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap. The existing `BookingController.submitClientReview marks reviewed true and updates status` test (`mobile/test/state/booking_controller_test.dart:391-412`) should still pass — it never asserted on `MockData.reviews`, only on `booking.reviewed`/`booking.status`/`controller.pastBookings`.

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/services/review_service.dart mobile/lib/data/mock_data.dart mobile/lib/state/app_state.dart mobile/test/services/review_service_test.dart
git commit -m "feat: add ReviewService.getClientReviews, Review.fromJson, and stop double-counting reviews in the mock array"
```

---

## Task 10: Rewrite `reviews_screen.dart` onto `ReviewService.getWorkerReviews`, thread `workerId` through both nav call sites

**Files:**
- Modify: `mobile/lib/screens/client/reviews_screen.dart`
- Modify: `mobile/lib/screens/worker/worker_profile_screen.dart` (1 nav call site — also fixes its "My Reviews" count badge, which was reading the same stale `MockData.reviews` this task retires)
- Modify: `mobile/lib/screens/client/pro_profile_screen.dart` (1 nav call site)
- Test: `mobile/test/screens/client/reviews_screen_test.dart` (create — none exists)

**Interfaces:**
- Consumes: `ReviewService.getWorkerReviews` from Task 9; `WorkerProfileController.ownProfile` from Task 6.
- Produces: `Routes.reviews` now expects `{'workerId': String}` instead of `{'workerName': String}`.

- [ ] **Step 1: Write the failing tests**

Create `mobile/test/screens/client/reviews_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/screens/client/reviews_screen.dart';

Widget _buildTestWidget({Object? arguments}) {
  return MaterialApp(
    onGenerateRoute: (settings) => MaterialPageRoute(
      settings: RouteSettings(arguments: arguments),
      builder: (_) => const ReviewsScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the empty state when opened with no workerId', (tester) async {
    await tester.pumpWidget(_buildTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('No reviews yet'), findsOneWidget);
  });

  testWidgets('shows the empty state when opened with an empty workerId', (tester) async {
    await tester.pumpWidget(_buildTestWidget(arguments: {'workerId': ''}));
    await tester.pumpAndSettle();

    expect(find.text('No reviews yet'), findsOneWidget);
  });
}
```

(A test asserting real fetched reviews render would need injecting a fake `ReviewService` into `ReviewsScreen`, but this screen constructs its own `ReviewService()` internally with no injection point per the plan below — matching `explore_screen.dart`'s existing `final _catalog = CatalogService();` pattern, which has the same limitation. These 2 tests cover the reachable-without-a-real-backend behavior; fuller coverage exists at the `ReviewService` unit level from Task 9.)

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd mobile && flutter test test/screens/client/reviews_screen_test.dart`
Expected: FAIL — the screen still reads `args['workerName']` and falls back to showing ALL of `MockData.reviews` when no argument is given (never an empty state) rather than the new "no workerId → nothing to show" behavior.

- [ ] **Step 3: Rewrite `reviews_screen.dart`**

Replace the entire content of `mobile/lib/screens/client/reviews_screen.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../services/review_service.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Full ratings & reviews screen — summary + distribution + review cards.
/// Reached from a pro's profile ("See all") and the worker "My Reviews" row,
/// both of which now pass a real {'workerId': ...} route argument.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  final _reviewService = ReviewService();
  List<Review> _reviews = [];
  bool _isLoading = true;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      final workerId = args is Map ? args['workerId'] as String? : null;
      if (workerId != null && workerId.isNotEmpty) {
        _load(workerId);
      } else {
        _isLoading = false;
      }
    }
  }

  Future<void> _load(String workerId) async {
    final reviews = await _reviewService.getWorkerReviews(workerId);
    if (!mounted) return;
    setState(() {
      _reviews = reviews;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reviews = _reviews;
    final total = reviews.length;
    final sum = reviews.fold<int>(0, (s, r) => s + r.rating);
    final avg = total == 0 ? 0.0 : sum / total;
    final dist = {for (var s = 5; s >= 1; s--) s: reviews.where((r) => r.rating == s).length};

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Reviews', subtitle: 'What clients say'),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: SL.teal))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                      children: [
                        _summary(avg, total, dist),
                        const SizedBox(height: 18),
                        Text('$total reviews', style: SL.sora(15.5)),
                        const SizedBox(height: 10),
                        if (reviews.isEmpty)
                          const SLEmptyState(
                            icon: Icons.star_border_rounded,
                            title: 'No reviews yet',
                            subtitle: 'Submitted reviews will appear here.',
                          )
                        else
                          for (var i = 0; i < reviews.length; i++) ...[
                            _ReviewCard(review: reviews[i]),
                            if (i != reviews.length - 1) const SizedBox(height: 11),
                          ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(double avg, int total, Map<int, int> dist) {
    return SLCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            children: [
              Text(avg.toStringAsFixed(1),
                  style: SL.sora(38, weight: FontWeight.w800, color: SL.teal, spacing: -.1)),
              const SizedBox(height: 2),
              SLStars(filled: avg.round(), size: 13),
              const SizedBox(height: 5),
              Text('$total reviews', style: SL.manrope(11.5, color: SL.hint)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (final entry in dist.entries) _distRow(entry.key, entry.value, total),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _distRow(int star, int count, int total) {
    final frac = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text('$star', style: SL.manrope(11, weight: FontWeight.w700, color: SL.muted)),
          const SizedBox(width: 3),
          const Icon(Icons.star_rounded, size: 11, color: SL.gold),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Container(
                height: 6,
                color: SL.divider,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: frac,
                  child: Container(color: SL.teal),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 16,
            child: Text('$count',
                textAlign: TextAlign.right, style: SL.manrope(11, color: SL.hint)),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final displayName = !review.targetWasWorker && review.clientName != null
        ? 'Client: ${review.clientName}'
        : review.name;

    return SLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(review.initials, gradient: review.gradient, size: 40),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, style: SL.manrope(13.5, weight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    SLStars(filled: review.rating, size: 11),
                  ],
                ),
              ),
              Text(review.when, style: SL.manrope(11, color: SL.hint)),
            ],
          ),
          const SizedBox(height: 10),
          Text(review.text, style: SL.manrope(12.5, color: SL.body, height: 1.55)),
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in review.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: SL.teal.withValues(alpha: .07),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_rounded, size: 11, color: SL.teal),
                        const SizedBox(width: 4),
                        Text(tag,
                            style: SL.manrope(11, weight: FontWeight.w700, color: SL.tealText)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
```

(`_ReviewCard` is byte-identical to the original — only `ReviewsScreen` itself changed, from a `StatelessWidget` computing everything from `MockData.reviews` in `build()`, to a `StatefulWidget` fetching real data once via `ReviewService` and holding it in local state.)

- [ ] **Step 4: Update the `worker_profile_screen.dart` nav call site (and its stale count badge)**

In `mobile/lib/screens/worker/worker_profile_screen.dart`, change:

```dart
                            _row(context, Icons.star_border_rounded, 'My Reviews',
                                '${MockData.reviews.where((r) => r.workerName == name).length}',
                                Routes.reviews,
                                arguments: {'workerName': name}),
```

to:

```dart
                            _row(context, Icons.star_border_rounded, 'My Reviews',
                                context.watch<WorkerProfileController>().ownProfile?.reviews.replaceAll(RegExp(r'[^\d]'), '') ?? '0',
                                Routes.reviews,
                                arguments: {'workerId': user?.id ?? ''}),
```

(`WorkerProfileController.ownProfile` is already loaded by this same screen's Task 6 `initState`-equivalent postFrameCallback — no new fetch is introduced here, just a second reader of data this screen already loads.)

- [ ] **Step 5: Update the `pro_profile_screen.dart` nav call site**

In `mobile/lib/screens/client/pro_profile_screen.dart`, change:

```dart
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews,
                                        arguments: {'workerName': pro.name}),
```

to:

```dart
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(context, Routes.reviews,
                                        arguments: {'workerId': pro.id}),
```

- [ ] **Step 6: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues. If `mock_data.dart`'s import becomes unused in `worker_profile_screen.dart` (it may still be needed for other `MockData.*` references in that file — check before removing), leave it; only remove an import `flutter analyze` actually flags.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 9 (plus this task's 2 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap.

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/screens/client/reviews_screen.dart mobile/lib/screens/worker/worker_profile_screen.dart mobile/lib/screens/client/pro_profile_screen.dart mobile/test/screens/client/reviews_screen_test.dart
git commit -m "feat: wire reviews_screen.dart to ReviewService.getWorkerReviews via a real workerId"
```

---

## Task 11: Fix `displayClientRating` across its 6 call sites, retire the now-dead `MockData` rating helpers

**Design note:** `displayClientRating(Booking b)` is a synchronous free function in `models.dart`, called inline from `Text`/`TextSpan` widgets across 6 sites in 5 worker screens. There's no per-client rating aggregate endpoint (only `GET /api/clients/:clientId/reviews`, a raw list) — computing a real average requires a network call, which a synchronous function can't do. Rather than asyncify every call site (a much larger, riskier change touching 5 files' widget trees), this moves the function onto `BookingController` (already a `ChangeNotifier`, already in scope at all 6 call sites, already the natural owner of booking/client data) with a small in-memory cache: a call with an uncached `clientId` triggers a background fetch and returns today's same fallback (`workerRatingOfClient` if set, else `'0.0 rating'`) immediately; once the fetch resolves, `notifyListeners()` fires and the next rebuild shows the real average. This is the same `ensure*Loaded`-on-read idiom as Task 3's `ensureBrowseProsLoaded` and Task 6's own-profile load, adapted for a per-id cache instead of a single value.

**Files:**
- Modify: `mobile/lib/models/models.dart` (delete the free `displayClientRating` function)
- Modify: `mobile/lib/state/app_state.dart` (`BookingController` — add `displayClientRating` + cache)
- Modify: `mobile/lib/screens/worker/complete_job_screen.dart`, `incoming_request_screen.dart`, `services_pricing_screen.dart`, `worker_jobs_screen.dart` (2 sites), `worker_job_detail_screen.dart` (6 call sites total)
- Modify: `mobile/lib/data/mock_data.dart` (delete the now-fully-unused rating helpers, verified in Step 6)
- Test: `mobile/test/state/booking_controller_test.dart` (extend)

**Interfaces:**
- Consumes: `ReviewService.getClientReviews` from Task 9.
- Produces: `BookingController({..., ReviewService? reviewService})` (new optional constructor param, backward-compatible with every existing test construction). `String BookingController.displayClientRating(Booking b)`.

- [ ] **Step 1: Write the failing test**

Add to `mobile/test/state/booking_controller_test.dart` (append inside `main()`; reuses the file's existing `Pro`/`Booking` construction conventions already visible elsewhere in that file):

```dart
  group('displayClientRating', () {
    test('returns the fallback immediately and the real average after the background fetch resolves', () async {
      final pro = Pro(id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal, trade: 'Plumber', rating: '4.9', reviews: '10', distance: '1', response: '1', price: '50', bio: 'B');
      final booking = Booking(
        id: 'b1',
        clientId: 'client-9',
        ref: 'BK-1',
        pro: pro,
        service: 'Plumbing',
        dateLabel: 'May 26',
        timeLabel: '10:00 AM',
        address: '123 Main St',
        total: '75',
      );
      final reviewService = FakeReviewServiceForRating()
        ..reviewsToReturn = [
          Review('Worker A', 'WA', SL.avatarTeal, 5, '8/1/2026', 'Great client', workerName: '', targetWasWorker: false),
          Review('Worker B', 'WB', SL.avatarTeal, 3, '8/2/2026', 'Fine', workerName: '', targetWasWorker: false),
        ];
      final controller = BookingController(bookingService: FakeBookingService(), reviewService: reviewService);

      final immediate = controller.displayClientRating(booking);
      expect(immediate, '0.0 rating');

      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final afterFetch = controller.displayClientRating(booking);
      expect(afterFetch, '4.0 rating');
    });

    test('falls back to workerRatingOfClient when set and nothing is cached yet', () {
      final pro = Pro(id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal, trade: 'Plumber', rating: '4.9', reviews: '10', distance: '1', response: '1', price: '50', bio: 'B');
      final booking = Booking(
        id: 'b2',
        clientId: 'client-10',
        ref: 'BK-2',
        pro: pro,
        service: 'Plumbing',
        dateLabel: 'May 26',
        timeLabel: '10:00 AM',
        address: '123 Main St',
        total: '75',
      )..workerRatingOfClient = 5;
      final controller = BookingController(bookingService: FakeBookingService(), reviewService: FakeReviewServiceForRating());

      expect(controller.displayClientRating(booking), '5.0 rating');
    });
  });
```

Add the small fake needed above, in the same file (near the other `Fake*` classes):

```dart
class FakeReviewServiceForRating extends ReviewService {
  List<Review> reviewsToReturn = [];

  @override
  Future<List<Review>> getClientReviews(String clientId, {int page = 1, int limit = 20}) async => reviewsToReturn;
}
```

Add the import for `ReviewService` at the top of the file if not already present:

```dart
import 'package:servlocal/services/review_service.dart';
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `cd mobile && flutter test test/state/booking_controller_test.dart`
Expected: FAIL — `BookingController` has no `reviewService` constructor param and no `displayClientRating` method; `Booking(...)` may not yet accept `clientId` as a named constructor param in this exact position (it was added in an earlier plan — if the test fails for a different reason than "method doesn't exist," check `Booking`'s constructor first before assuming this task's own changes are wrong).

- [ ] **Step 3: Add `displayClientRating` and its cache to `BookingController`**

In `mobile/lib/state/app_state.dart`, change:

```dart
class BookingController extends ChangeNotifier {
  final BookingService _bookingService;

  BookingController({BookingService? bookingService, List<Booking>? initialBookings})
      : _bookingService = bookingService ?? BookingService(),
        _allBookings = initialBookings ?? [];
```

to:

```dart
class BookingController extends ChangeNotifier {
  final BookingService _bookingService;
  final ReviewService _reviewService;

  BookingController({BookingService? bookingService, ReviewService? reviewService, List<Booking>? initialBookings})
      : _bookingService = bookingService ?? BookingService(),
        _reviewService = reviewService ?? ReviewService(),
        _allBookings = initialBookings ?? [];

  final Map<String, String> _clientRatingCache = {};
  final Set<String> _loadingClientRatingIds = {};

  /// Synchronous by necessity (called inline from Text widgets across 6
  /// screens) — returns a cached real average once available, and triggers
  /// a one-time background fetch per clientId otherwise. See Task 11's plan
  /// note for why this shape was chosen over asyncifying every call site.
  String displayClientRating(Booking b) {
    final fallback = (b.workerRatingOfClient != null && b.workerRatingOfClient! > 0)
        ? '${b.workerRatingOfClient!.toDouble().toStringAsFixed(1)} rating'
        : '0.0 rating';
    if (b.clientId.isEmpty) return fallback;
    final cached = _clientRatingCache[b.clientId];
    if (cached != null) return cached;
    if (!_loadingClientRatingIds.contains(b.clientId)) {
      _loadingClientRatingIds.add(b.clientId);
      _reviewService.getClientReviews(b.clientId).then((reviews) {
        _loadingClientRatingIds.remove(b.clientId);
        if (reviews.isEmpty) {
          _clientRatingCache[b.clientId] = fallback;
        } else {
          final avg = reviews.fold<int>(0, (s, r) => s + r.rating) / reviews.length;
          _clientRatingCache[b.clientId] = '${avg.toStringAsFixed(1)} rating';
        }
        notifyListeners();
      });
    }
    return fallback;
  }
```

Add the import for `ReviewService` near the top of `app_state.dart` alongside the other `services/*.dart` imports, if not already present:

```dart
import '../services/review_service.dart';
```

- [ ] **Step 4: Delete the free `displayClientRating` function from `models.dart`**

In `mobile/lib/models/models.dart`, delete the entire function (currently lines 88-99):

```dart
/// Dynamic helper for displaying a client's real average rating (calculated from worker reviews).
String displayClientRating(Booking b) {
  final rating = MockData.getClientRating(b.clientName);
  final count = MockData.getClientReviewCount(b.clientName);
  if (count > 0 && rating > 0) {
    return '${rating.toStringAsFixed(1)} rating';
  }
  if (b.workerRatingOfClient != null && b.workerRatingOfClient! > 0) {
    return '${b.workerRatingOfClient!.toDouble().toStringAsFixed(1)} rating';
  }
  return '0.0 rating';
}
```

- [ ] **Step 5: Update all 6 call sites**

In `mobile/lib/screens/worker/complete_job_screen.dart`, change:

```dart
                                    TextSpan(text: _booking != null ? ' ${displayClientRating(_booking!)} · ' : ' 5.0 rating · '),
```

to:

```dart
                                    TextSpan(text: _booking != null ? ' ${context.watch<BookingController>().displayClientRating(_booking!)} · ' : ' 5.0 rating · '),
```

In `mobile/lib/screens/worker/incoming_request_screen.dart`, change:

```dart
                        TextSpan(text: ' ${displayClientRating(b)}'),
```

to:

```dart
                        TextSpan(text: ' ${context.watch<BookingController>().displayClientRating(b)}'),
```

In `mobile/lib/screens/worker/services_pricing_screen.dart`, change:

```dart
                        TextSpan(text: ' ${displayClientRating(booking)} · '),
```

to:

```dart
                        TextSpan(text: ' ${context.watch<BookingController>().displayClientRating(booking)} · '),
```

In `mobile/lib/screens/worker/worker_jobs_screen.dart`, this exact line appears **twice** (once near `TextSpan(text: b.service)` around line 291, once again near an identical `TextSpan(text: b.service)` around line 456 — a second, separate list-rendering section in the same file). Apply the same change at **both** occurrences:

```dart
                        TextSpan(text: ' ${displayClientRating(b)} · '),
```

to:

```dart
                        TextSpan(text: ' ${context.watch<BookingController>().displayClientRating(b)} · '),
```

In `mobile/lib/screens/worker/worker_job_detail_screen.dart`, change:

```dart
                                  TextSpan(text: b != null ? ' ${displayClientRating(b)}' : ' 0.0 rating'),
```

to:

```dart
                                  TextSpan(text: b != null ? ' ${context.watch<BookingController>().displayClientRating(b)}' : ' 0.0 rating'),
```

- [ ] **Step 6: Verify and delete the now-fully-unused `MockData` rating helpers**

Run: `cd mobile && grep -rn "getWorkerRating\|getClientRating\|getWorkerReviewCount\|getClientReviewCount\|_findPro" lib/ --include=*.dart`

Confirm every remaining match is inside `mock_data.dart` itself (the helpers' own definitions) — Tasks 5, 6, and this task should have removed every call site. If any call site outside `mock_data.dart` still shows up, stop and investigate before deleting (do not delete a helper something still calls).

Once confirmed unused, delete from `mobile/lib/data/mock_data.dart`: `_findPro`, `getWorkerRating`, `getWorkerReviewCount`, `getWorkerRatingFormatted`, `getClientRating`, `getClientReviewCount`, `getClientRatingFormatted` (the full block spanning what was originally lines 755-844 in the plan-writing research — locate by these exact method names, since line numbers have shifted after Tasks 1-10's edits to this file).

- [ ] **Step 7: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 10 (plus this task's 2 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap.

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/state/app_state.dart mobile/lib/data/mock_data.dart mobile/lib/screens/worker/complete_job_screen.dart mobile/lib/screens/worker/incoming_request_screen.dart mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/worker/worker_jobs_screen.dart mobile/lib/screens/worker/worker_job_detail_screen.dart mobile/test/state/booking_controller_test.dart
git commit -m "feat: move displayClientRating onto BookingController with a real per-client cache, retire dead MockData rating helpers"
```

---

## Task 12: Wire `categories_screen.dart` to real category data

**Scope correction found during planning:** the design doc's "pass the real category id into Explore's filter instead of a label string" doesn't hold up cleanly. Research found `explore_screen.dart`'s `_categoryFilter` is treated as a plain label **string** everywhere it's used — `_gigsResults`' substring match (`hay.contains(cat)` against `'${g.category} ${g.title}'`), the legacy pros-search keyword matcher, and the filter sheet's own separate hardcoded label-based category chips (a second, independent category-selection mechanism in the same screen, unrelated to `categories_screen.dart`'s navigation). `ServiceGig` doesn't even carry a `categoryId` field today. Converting Explore's filter to be id-based would mean redesigning its filter architecture — a materially larger, riskier change than "wire the categories browse screen." This task instead: (1) makes `categories_screen.dart` itself fully real (real `id`/`group`-based category data, no fake worker count), and (2) keeps the navigation into Explore passing the category **name** exactly as it does today, unchanged — Explore's existing string-based filter already works correctly against a real category name, it just wasn't fed one from a real source before. The `id` field is still added to `ServiceCategory` (useful, low-cost, and closes the "no id" gap this task's own audit flagged) even though nothing consumes it downstream yet.

**Files:**
- Modify: `mobile/lib/data/mock_data.dart` (`ServiceCategory` — add `id`/`group` fields + `.fromJson`)
- Modify: `mobile/lib/services/catalog_service.dart` (add `fetchCategoryGroups()`, alongside the existing `fetchCategories()` — which stays untouched, since `GigController.loadCategories()` already depends on its current flattened shape)
- Modify: `mobile/lib/screens/client/categories_screen.dart`
- Test: `mobile/test/services/catalog_service_test.dart` (extend), `mobile/test/screens/client/categories_screen_test.dart` (create — none exists)

**Interfaces:**
- Consumes: nothing from earlier tasks in this plan.
- Produces: `ServiceCategory.fromJson(Map<String, dynamic>, {String group})`, `ServiceCategory.id`/`.group` fields. `CatalogService.fetchCategoryGroups() → Future<List<Map<String, dynamic>>>` (returns the backend's `groups` array verbatim — `[{group, categories: [{id, name, icon}]}]`).

- [ ] **Step 1: Write the failing tests**

Add to `mobile/test/services/catalog_service_test.dart` (append a new `group`):

```dart
  group('fetchCategoryGroups', () {
    test('returns the groups array verbatim, preserving group/category structure', () async {
      final api = FakeApiClient({
        '/categories': {
          'groups': [
            {
              'group': 'Home Repair',
              'categories': [
                {'id': 'cat-1', 'name': 'Plumbing', 'icon': 'plumbing'},
              ],
            },
          ],
        },
      });
      final service = CatalogService(api: api);

      final groups = await service.fetchCategoryGroups();

      expect(groups.length, 1);
      expect(groups.first['group'], 'Home Repair');
      expect((groups.first['categories'] as List).first, {'id': 'cat-1', 'name': 'Plumbing', 'icon': 'plumbing'});
    });

    test('returns an empty list when the response has no groups array', () async {
      final api = FakeApiClient({'/categories': <String, dynamic>{}});
      final service = CatalogService(api: api);

      final groups = await service.fetchCategoryGroups();

      expect(groups, isEmpty);
    });
  });
```

Create `mobile/test/screens/client/categories_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/screens/client/categories_screen.dart';

void main() {
  testWidgets('shows the empty state when categories fail to load (no network in the test environment)',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CategoriesScreen()));
    await tester.pumpAndSettle();

    expect(find.text('No categories found'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd mobile && flutter test test/services/catalog_service_test.dart test/screens/client/categories_screen_test.dart`
Expected: FAIL — `CatalogService.fetchCategoryGroups` doesn't exist yet; `CategoriesScreen` still renders synchronously from `MockData.repairCategories`/etc. so it never shows "No categories found" on an empty/failed fetch (there is no fetch at all yet).

- [ ] **Step 3: Add `ServiceCategory.id`/`.group`/`.fromJson`**

In `mobile/lib/data/mock_data.dart`, change:

```dart
class ServiceCategory {
  const ServiceCategory(this.label, this.icon, {this.pros = 0});
  final String label;
  final IconData icon;
  final int pros;
}
```

to:

```dart
class ServiceCategory {
  const ServiceCategory(this.label, this.icon, {this.pros = 0, this.id = '', this.group = ''});
  final String label;
  final IconData icon;
  final int pros;
  final String id;
  final String group;

  factory ServiceCategory.fromJson(Map<String, dynamic> json, {String group = ''}) {
    return ServiceCategory(
      json['name'] as String? ?? '',
      _iconFor(json['icon'] as String?),
      id: json['id'] as String? ?? '',
      group: group,
    );
  }

  static IconData _iconFor(String? key) {
    final k = (key ?? '').toLowerCase();
    if (k.contains('plumb')) return Icons.plumbing_outlined;
    if (k.contains('electric') || k.contains('bolt')) return Icons.bolt_outlined;
    if (k.contains('clean')) return Icons.cleaning_services_outlined;
    if (k.contains('lawn') || k.contains('landscap')) return Icons.grass_outlined;
    if (k.contains('carpent') || k.contains('handyman')) return Icons.handyman_outlined;
    if (k.contains('tutor') || k.contains('book')) return Icons.menu_book_outlined;
    if (k.contains('ac') || k.contains('hvac') || k.contains('heat')) return Icons.ac_unit_outlined;
    if (k.contains('paint')) return Icons.format_paint_outlined;
    if (k.contains('pest')) return Icons.pest_control_outlined;
    if (k.contains('mov')) return Icons.local_shipping_outlined;
    if (k.contains('pet')) return Icons.pets_outlined;
    if (k.contains('car') || k.contains('auto') || k.contains('mechanic')) return Icons.directions_car_outlined;
    return Icons.build_outlined;
  }
}
```

(Existing `static const` lists — `homeCategories`, `repairCategories`, `careCategories`, `personalCategories` — keep compiling unchanged: `id`/`group` default to `''` via the new optional named params, matching the existing `pros = 0` default pattern. These lists are left in place; `categories_screen.dart` stops reading them in this task, but `homeCategories` is still used by `home_screen.dart`'s separate category row, out of this task's scope.)

- [ ] **Step 4: Add `CatalogService.fetchCategoryGroups()`**

In `mobile/lib/services/catalog_service.dart`, add this method (place it right after the existing `fetchCategories()` method, before `fetchFavourites()`):

```dart
  /// Unlike fetchCategories() (which flattens into a bare list of category
  /// maps for GigController's category picker), this preserves the backend's
  /// {group, categories} structure for screens that need to group by it.
  Future<List<Map<String, dynamic>>> fetchCategoryGroups() async {
    final res = await _api.get('/categories');
    if (res is Map<String, dynamic> && res['groups'] is List) {
      return (res['groups'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }
```

- [ ] **Step 5: Run `flutter analyze` and the service test**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test test/services/catalog_service_test.dart`
Expected: PASS (all tests, including the 2 new ones).

- [ ] **Step 6: Rewrite `categories_screen.dart`**

Replace the entire content of `mobile/lib/screens/client/categories_screen.dart` with:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../services/catalog_service.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// S — All Categories with live search filtering, grouped by the backend's
/// real category groups (no more three hardcoded lists / fake worker counts).
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final _catalogService = CatalogService();
  String _query = '';
  List<ServiceCategory> _allCategories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final groups = await _catalogService.fetchCategoryGroups();
      final all = <ServiceCategory>[];
      for (final g in groups) {
        final groupName = g['group'] as String? ?? '';
        final cats = g['categories'] as List? ?? [];
        for (final c in cats) {
          if (c is Map<String, dynamic>) {
            all.add(ServiceCategory.fromJson(c, group: groupName));
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _allCategories = all;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ServiceCategory> _filter(List<ServiceCategory> list) {
    if (_query.isEmpty) return list;
    return list.where((c) => c.label.toLowerCase().contains(_query)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final byGroup = <String, List<ServiceCategory>>{};
    for (final c in _filter(_allCategories)) {
      byGroup.putIfAbsent(c.group, () => []).add(c);
    }
    final hasResults = byGroup.isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'All Categories',
              subtitle: _query.isNotEmpty ? 'Filtered by "${_searchCtrl.text}"' : null,
              bottom: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  style: SL.manrope(13.5, color: Colors.white),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    icon: Icon(Icons.search_rounded,
                        size: 18, color: Colors.white.withValues(alpha: .85)),
                    hintText: 'Search categories…',
                    hintStyle: SL.manrope(13.5, color: Colors.white.withValues(alpha: .7)),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: SL.teal))
                  : !hasResults
                      ? SLEmptyState(
                          icon: Icons.search_off_rounded,
                          title: 'No categories found',
                          subtitle: 'Try searching for something else like "Plumbing", "Cleaning", or "Moving".',
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(22, 20, 22, 34),
                          children: [
                            for (final entry in byGroup.entries) ...[
                              SLSectionLabel(entry.key),
                              const SizedBox(height: 10),
                              _group(context, entry.value),
                              const SizedBox(height: 18),
                            ],
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(BuildContext context, List<ServiceCategory> cats) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: SL.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < cats.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pushNamed(context, Routes.explore,
                  arguments: {'category': cats[i].label}),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration: BoxDecoration(
                  border: i == cats.length - 1
                      ? null
                      : const Border(bottom: BorderSide(color: SL.divider)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(cats[i].icon, size: 19, color: SL.teal),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(cats[i].label,
                          style: SL.manrope(14, weight: FontWeight.w700)),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: SL.faint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```

(The per-category worker-count pill — `Text('${cats[i].pros} pros', ...)` and its surrounding `Container` — is fully removed, per the approved decision; nothing replaces it, matching the same "cut, don't fake" treatment applied to the messages inbox in Task 8.)

- [ ] **Step 7: Run `flutter analyze` and the full test suite**

Run: `cd mobile && flutter analyze`
Expected: 0 issues.

Run: `cd mobile && flutter test`
Expected: same pass count as after Task 11 (plus this task's 3 new tests), no new failures beyond the one known pre-existing `review_screen_test.dart` gap.

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/data/mock_data.dart mobile/lib/services/catalog_service.dart mobile/lib/screens/client/categories_screen.dart mobile/test/services/catalog_service_test.dart mobile/test/screens/client/categories_screen_test.dart
git commit -m "feat: wire categories_screen.dart to real category data via CatalogService.fetchCategoryGroups"
```

---

## Post-plan note: dead mock imports item dropped

The design doc's "dead mock imports cleanup" item (`job_offers_screen.dart`, `favourites_screen.dart`) turned out to rest on a false premise. Both files import `mock_data.dart` for zero `MockData.*` static-member calls, exactly as the audit found — but each also uses another public class that happens to live in the same file (`JobOffer` in `job_offers_screen.dart`; `Pro` in `favourites_screen.dart`), with real `.fromJson` parsing, not placeholder data. Deleting either import would break compilation. There is nothing to do here — no Task 13. (A real cleanup — splitting `JobOffer`/`Pro` out of `mock_data.dart` into `models.dart`, where the rest of this plan's real-data classes live — is a plausible Phase 4 polish item, not a Phase 2 wiring task.)

## Plan complete: Tasks 1-12

This closes every item in the design doc's approved scope except subscription and worker verification (explicitly deferred, see the design doc's Non-Goals) and the dead-imports item above (dropped, false premise).
