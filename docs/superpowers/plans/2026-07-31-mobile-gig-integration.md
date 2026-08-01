# Mobile Worker Gig Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire the Flutter mobile app (`mobile/`) to the live `/api/gigs` backend REST API for creating, editing, managing, uploading photos, and browsing worker service gigs.

**Architecture:** Extend `ServiceGig` with `fromJson` and `photoUrls`, implement `GigService` using `ApiClient`, create `GigController` (`ChangeNotifier`) for managing gig state and active category mappings, register it in `main.dart`, and wire `create_gig_screen.dart`, `services_pricing_screen.dart`, `worker_gig_details_screen.dart`, and `explore_screen.dart`.

**Tech Stack:** Flutter, Dart, Provider (`ChangeNotifier`), `http` (`ApiClient`), `flutter_test`.

## Global Constraints

- Mobile root path: `mobile/`
- Target strict API interaction with backend `/api/gigs` endpoints.
- `flutter analyze` must remain at or below the 2-issue baseline (`withOpacity` deprecations in `client_account_screens.dart`).
- All styling must strictly use `AppColors`, `AppTypography`, `AppRadius`, and shared `SL` widgets.

---

### Task 1: `ServiceGig` Model Serialization & `GigService` API Client

**Files:**
- Modify: `mobile/lib/models/models.dart:270-310`
- Create: `mobile/lib/services/gig_service.dart`
- Test: `mobile/test/services/gig_service_test.dart`

**Interfaces:**
- Produces: `ServiceGig.fromJson(Map<String, dynamic> json)`; `ServiceGig.photoUrls` (`List<String>`); `GigService` methods (`getMyGigs`, `fetchGigs`, `createGig`, `updateGig`, `deleteGig`, `uploadPhoto`).

- [ ] **Step 1: Update `ServiceGig` in `mobile/lib/models/models.dart`**

In `mobile/lib/models/models.dart`, update `ServiceGig`:
```dart
class ServiceGig {
  ServiceGig({
    required this.id,
    required this.title,
    required this.category,
    required this.price,
    this.priceType = 'Flat Rate',
    this.turnaround = '< 2 hrs',
    required this.description,
    this.whatsIncluded = const [],
    this.isActive = true,
    required this.workerName,
    required this.workerAvatar,
    this.workerRating = 4.9,
    this.reviewCount = 127,
    this.workerId = '',
    this.workerBio = 'Licensed Master Professional with 10+ years experience in emergency local repairs.',
    this.viewsCount = 142,
    this.bookingsCount = 28,
    this.photos = const [],
    this.photoUrls = const [],
  });

  final String id;
  String title;
  String category;
  String price;
  String priceType;
  String turnaround;
  String description;
  List<String> whatsIncluded;
  bool isActive;
  final String workerName;
  final String workerAvatar;
  final double workerRating;
  final int reviewCount;
  final String workerId;
  final String workerBio;
  int viewsCount;
  int bookingsCount;
  List<Uint8List> photos;
  List<String> photoUrls;

  factory ServiceGig.fromJson(Map<String, dynamic> json) {
    final catObj = json['category'] as Map<String, dynamic>?;
    final workerObj = json['worker'] as Map<String, dynamic>?;
    final rawPriceType = json['priceType'] as String? ?? 'FIXED';

    return ServiceGig(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      category: catObj?['name'] as String? ?? 'General',
      price: '\$${json['price'] ?? '0'}',
      priceType: switch (rawPriceType) {
        'HOURLY' => 'Hourly',
        'STARTING_AT' => 'Visit Fee',
        _ => 'Flat Rate',
      },
      turnaround: json['estimatedDurationMinutes'] != null
          ? '< ${json['estimatedDurationMinutes']} mins'
          : '< 2 hrs',
      description: json['description'] as String? ?? '',
      whatsIncluded: const [],
      isActive: json['active'] as bool? ?? true,
      workerName: workerObj?['fullName'] as String? ?? 'Service Worker',
      workerAvatar: _initials(workerObj?['fullName'] as String? ?? 'SW'),
      workerRating: 4.9,
      reviewCount: 12,
      workerId: json['workerId'] as String? ?? '',
      workerBio: workerObj?['trade'] as String? ?? 'Verified Service Pro',
      viewsCount: json['viewsCount'] as int? ?? 0,
      bookingsCount: json['bookingsCount'] as int? ?? 0,
      photos: const [],
      photoUrls: (json['photoUrls'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : 'W';
  }
}
```

- [ ] **Step 2: Create `mobile/lib/services/gig_service.dart`**

Write `mobile/lib/services/gig_service.dart`:
```dart
import '../models/models.dart';
import 'api_client.dart';

class GigService {
  final ApiClient _api;

  GigService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<List<ServiceGig>> getMyGigs() async {
    final res = await _api.get('/gigs/me');
    if (res is List) {
      return res.map((e) => ServiceGig.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<List<ServiceGig>> fetchGigs({String? categoryId, String? query}) async {
    final queryParams = <String>[];
    if (categoryId != null && categoryId.isNotEmpty) {
      queryParams.add('categoryId=${Uri.encodeComponent(categoryId)}');
    }
    if (query != null && query.trim().isNotEmpty) {
      queryParams.add('query=${Uri.encodeComponent(query.trim())}');
    }

    final path = queryParams.isEmpty ? '/gigs' : '/gigs?${queryParams.join('&')}';
    final res = await _api.get(path);

    if (res is Map<String, dynamic> && res['gigs'] is List) {
      final list = res['gigs'] as List;
      return list.map((e) => ServiceGig.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<ServiceGig> createGig({
    required String categoryId,
    required String title,
    required String description,
    required double price,
    String priceType = 'FIXED',
    int? estimatedDurationMinutes,
    List<String>? photoUrls,
  }) async {
    final res = await _api.post('/gigs', {
      'categoryId': categoryId,
      'title': title,
      'description': description,
      'price': price,
      'priceType': priceType,
      if (estimatedDurationMinutes != null) 'estimatedDurationMinutes': estimatedDurationMinutes,
      if (photoUrls != null && photoUrls.isNotEmpty) 'photoUrls': photoUrls,
    });
    return ServiceGig.fromJson(res as Map<String, dynamic>);
  }

  Future<ServiceGig> updateGig(String id, Map<String, dynamic> data) async {
    final res = await _api.patch('/gigs/$id', data);
    return ServiceGig.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteGig(String id) async {
    await _api.delete('/gigs/$id');
  }

  Future<String> uploadPhoto(List<int> bytes, String filename) async {
    final res = await _api.postMultipart('/gigs/photos', 'file', bytes, filename);
    if (res is Map<String, dynamic> && res['photoUrl'] is String) {
      return res['photoUrl'] as String;
    }
    throw ApiException(statusCode: 500, message: 'Failed to upload gig photo');
  }
}
```

- [ ] **Step 3: Create `mobile/test/services/gig_service_test.dart`**

Write `mobile/test/services/gig_service_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

void main() {
  test('ServiceGig.fromJson parses backend JSON payload correctly', () {
    final json = {
      'id': 'gig-123',
      'workerId': 'worker-456',
      'title': 'Emergency Leak Repair',
      'description': 'Kitchen and bathroom leak repair',
      'price': '120.00',
      'priceType': 'FIXED',
      'active': true,
      'viewsCount': 15,
      'photoUrls': ['https://res.cloudinary.com/test/image/upload/v1/gig.jpg'],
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

- [ ] **Step 4: Run Test**

Run from `mobile/`: `flutter test test/services/gig_service_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/models/models.dart mobile/lib/services/gig_service.dart mobile/test/services/gig_service_test.dart
git commit -m "feat: add ServiceGig fromJson and GigService API client"
```

---

### Task 2: `GigController` State Management

**Files:**
- Modify: `mobile/lib/state/app_state.dart`
- Modify: `mobile/lib/main.dart`
- Test: `mobile/test/state/gig_controller_test.dart`

**Interfaces:**
- Produces: `GigController` class extending `ChangeNotifier` providing `myGigs`, `browseGigs`, `loadCategories`, `loadMyGigs`, `loadBrowseGigs`, `createGig`, `toggleGigActive`, `deleteGig`, `uploadPhoto`.

- [ ] **Step 1: Add `GigController` to `mobile/lib/state/app_state.dart`**

In `mobile/lib/state/app_state.dart`, import `../services/gig_service.dart` and add `GigController`:
```dart
import '../services/gig_service.dart';

class GigController extends ChangeNotifier {
  final GigService _gigService;
  final CatalogService _catalogService;

  GigController({GigService? gigService, CatalogService? catalogService})
      : _gigService = gigService ?? GigService(),
        _catalogService = catalogService ?? CatalogService();

  List<ServiceGig> _myGigs = [];
  List<ServiceGig> _browseGigs = [];
  Map<String, String> _categoryMap = {};
  bool isLoading = false;
  String? errorMessage;

  List<ServiceGig> get myGigs => List.unmodifiable(_myGigs);
  List<ServiceGig> get browseGigs => List.unmodifiable(_browseGigs);
  List<String> get categoryNames => _categoryMap.keys.toList();

  Future<void> loadCategories() async {
    try {
      final cats = await _catalogService.fetchCategories();
      _categoryMap = {
        for (final c in cats)
          if (c['name'] is String && c['id'] is String) c['name'] as String: c['id'] as String
      };
      notifyListeners();
    } catch (_) {}
  }

  String? getCategoryId(String categoryName) => _categoryMap[categoryName];

  Future<void> loadMyGigs() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _myGigs = await _gigService.getMyGigs();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadBrowseGigs({String? categoryName, String? query}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final catId = categoryName != null ? _categoryMap[categoryName] : null;
      _browseGigs = await _gigService.fetchGigs(categoryId: catId, query: query);
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<ServiceGig> createGig({
    required String categoryName,
    required String title,
    required String description,
    required double price,
    required String priceType,
    List<String>? photoUrls,
  }) async {
    var categoryId = _categoryMap[categoryName];
    if (categoryId == null) {
      await loadCategories();
      categoryId = _categoryMap[categoryName];
    }

    if (categoryId == null) {
      throw ApiException(statusCode: 400, message: 'Invalid category selected');
    }

    final apiPriceType = switch (priceType) {
      'Hourly' => 'HOURLY',
      'Visit Fee' => 'STARTING_AT',
      _ => 'FIXED',
    };

    final newGig = await _gigService.createGig(
      categoryId: categoryId,
      title: title,
      description: description,
      price: price,
      priceType: apiPriceType,
      photoUrls: photoUrls,
    );

    _myGigs.insert(0, newGig);
    notifyListeners();
    return newGig;
  }

  Future<void> toggleGigActive(ServiceGig gig) async {
    final updated = await _gigService.updateGig(gig.id, {'active': !gig.isActive});
    final idx = _myGigs.indexWhere((g) => g.id == gig.id);
    if (idx != -1) {
      _myGigs[idx] = updated;
      notifyListeners();
    }
  }

  Future<void> deleteGig(String id) async {
    await _gigService.deleteGig(id);
    _myGigs.removeWhere((g) => g.id == id);
    notifyListeners();
  }

  Future<String> uploadPhoto(Uint8List bytes) async {
    final filename = 'gig_${DateTime.now().millisecondsSinceEpoch}.jpg';
    return await _gigService.uploadPhoto(bytes, filename);
  }
}
```

- [ ] **Step 2: Register `GigController` in `mobile/lib/main.dart`**

In `mobile/lib/main.dart`:
```dart
ChangeNotifierProvider(create: (_) => GigController()),
```

- [ ] **Step 3: Create `mobile/test/state/gig_controller_test.dart`**

Write `mobile/test/state/gig_controller_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('GigController initializes with empty lists', () {
    final controller = GigController();
    expect(controller.myGigs, isEmpty);
    expect(controller.browseGigs, isEmpty);
    expect(controller.isLoading, isFalse);
  });
}
```

- [ ] **Step 4: Run Test**

Run: `cd mobile && flutter test test/state/gig_controller_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/lib/main.dart mobile/test/state/gig_controller_test.dart
git commit -m "feat: add GigController state management and provider registration"
```

---

### Task 3: Screen Wiring for Worker & Client Screens

**Files:**
- Modify: `mobile/lib/screens/worker/create_gig_screen.dart`
- Modify: `mobile/lib/screens/worker/services_pricing_screen.dart`
- Modify: `mobile/lib/screens/worker/worker_gig_details_screen.dart`
- Modify: `mobile/lib/screens/client/explore_screen.dart`

- [ ] **Step 1: Wire `create_gig_screen.dart`**

Update `_save()` and photo picking in `mobile/lib/screens/worker/create_gig_screen.dart` to call `GigController`:
- Photo picking: upload selected bytes via `GigController.uploadPhoto(bytes)` and append returned URL to `_photoUrls`.
- On Publish/Save: parse price double, call `context.read<GigController>().createGig(...)`, show `slSnack` on success or error, pop screen.

- [ ] **Step 2: Wire `services_pricing_screen.dart`**

In `mobile/lib/screens/worker/services_pricing_screen.dart`:
- Read `context.watch<GigController>().myGigs`.
- Trigger `context.read<GigController>().loadMyGigs()` in `initState`.

- [ ] **Step 3: Wire `worker_gig_details_screen.dart`**

In `mobile/lib/screens/worker/worker_gig_details_screen.dart`:
- Wire "Pause Gig" / "Activate Gig" to `context.read<GigController>().toggleGigActive(gig)`.
- Wire "Delete Gig" to `context.read<GigController>().deleteGig(gig.id)` and pop screen.

- [ ] **Step 4: Wire `explore_screen.dart`**

In `mobile/lib/screens/client/explore_screen.dart`:
- Read `context.watch<GigController>().browseGigs` for "Browse Gigs" tab.
- Trigger `context.read<GigController>().loadBrowseGigs()` in `initState`.

- [ ] **Step 5: Run Static Analysis & Tests**

Run:
```bash
cd mobile && flutter analyze
flutter test
```
Expected: `flutter analyze` reports exactly 2 issues (baseline), and all tests pass.

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/screens/worker/create_gig_screen.dart mobile/lib/screens/worker/services_pricing_screen.dart mobile/lib/screens/worker/worker_gig_details_screen.dart mobile/lib/screens/client/explore_screen.dart
git commit -m "feat: wire mobile worker and client screens to GigController and live API"
```
