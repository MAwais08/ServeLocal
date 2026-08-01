# Mobile Worker Gig Integration Design

## Overview

This specification details the frontend mobile application (`mobile/`) integration for Worker Service Gigs with the live Express backend API (`/api/gigs`). It covers API client methods, state management (`GigController`), data mapping, image uploading to Cloudinary, and screen-level wiring for creating, editing, managing, and browsing gigs.

## Non-Negotiable Constraints & Business Rules

1. **Strict API Only**: Gigs are fetched, created, edited, paused, and deleted via real REST API calls to the backend (`/api/gigs`).
2. **Category ID Mapping**: Display category names (e.g. `'Plumbing'`) are mapped to backend UUIDs using active categories from `GET /api/categories`.
3. **Cloudinary Uploads**: Photo selection immediately uploads image bytes via `POST /api/gigs/photos` to obtain remote Cloudinary URLs, which are stored in the gig's `photoUrls` array.
4. **Light Mode & Design Tokens**: All UI elements comply with `AppColors`, `AppTypography`, `AppRadius`, and shared `SL` widgets. `flutter analyze` must maintain its documented baseline.

---

## 1. Data Model Updates (`mobile/lib/models/models.dart`)

Update `ServiceGig` class to support `photoUrls` and JSON serialization:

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
    this.workerBio = 'Master Professional',
    this.viewsCount = 0,
    this.bookingsCount = 0,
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
      id: json['id'] as String,
      title: json['title'] as String,
      category: catObj?['name'] as String? ?? 'General',
      price: '\$${json['price']}',
      priceType: switch (rawPriceType) {
        'HOURLY' => 'Hourly',
        'STARTING_AT' => 'Visit Fee',
        _ => 'Flat Rate',
      },
      turnaround: json['estimatedDurationMinutes'] != null
          ? '< ${json['estimatedDurationMinutes']} mins'
          : '< 2 hrs',
      description: json['description'] as String,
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

---

## 2. Service Layer (`mobile/lib/services/gig_service.dart`)

```dart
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

---

## 3. State Controller (`mobile/lib/state/app_state.dart`)

Add `GigController` class extending `ChangeNotifier`:

```dart
class GigController extends ChangeNotifier {
  final GigService _gigService = GigService();
  final CatalogService _catalogService = CatalogService();

  List<ServiceGig> _myGigs = [];
  List<ServiceGig> _browseGigs = [];
  Map<String, String> _categoryMap = {}; // name -> id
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
      errorMessage = e.toString();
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
      errorMessage = e.toString();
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
    final categoryId = _categoryMap[categoryName];
    if (categoryId == null) {
      throw ApiException(statusCode: 400, message: 'Invalid category selection');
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

---

## 4. Screen Updates

1. **`main.dart`**:
   - Register `ChangeNotifierProvider(create: (_) => GigController())`.
2. **`create_gig_screen.dart`**:
   - On init, calls `GigController.loadCategories()`.
   - On photo selection, calls `GigController.uploadPhoto(bytes)` and stores Cloudinary URL.
   - On submit, calls `GigController.createGig(...)`, shows loading spinner during API request, surfaces error snackbar on failure, pops on success.
3. **`services_pricing_screen.dart`**:
   - Reads `context.watch<GigController>().myGigs`.
   - Trigger `loadMyGigs()` in `initState`.
4. **`explore_screen.dart`**:
   - Reads `context.watch<GigController>().browseGigs`.
   - Trigger `loadBrowseGigs()` in `initState`.
5. **`worker_gig_details_screen.dart`**:
   - Pause/Resume button triggers `GigController.toggleGigActive(gig)`.
   - Delete button triggers `GigController.deleteGig(gig.id)`.

---

## 5. Testing Plan

- Flutter widget and unit tests in `mobile/test/state/gig_controller_test.dart` testing `GigController` interactions with `GigService`.
- Verify `flutter analyze` clean output.
