import 'package:flutter_timezone/flutter_timezone.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/gig_service.dart';
import '../services/mock_services.dart' hide AuthService;
import '../services/notification_service.dart';
import '../services/quote_service.dart';
import '../services/review_service.dart';
import '../services/subscription_service.dart';
import '../services/worker_service.dart';
import '../theme.dart';

String _parseInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'CL';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

/// Current signed-in user + selected role. Backs the auth toggle and the
/// dynamic greeting/avatar shown around the app.
class SessionState extends ChangeNotifier {
  final AuthService _auth = AuthService();
  UserRole _role = UserRole.client;
  AppUser? _user;
  bool busy = false;
  String? errorMessage;

  SessionState() {
    ApiClient.onSessionRejected = _endRejectedSession;
  }

  /// Set by the app root: takes the user back to the first screen. Sign-out
  /// buttons do this themselves; a server-side rejection has no button.
  VoidCallback? onSessionEnded;

  bool _endingSession = false;

  /// The server refused our token (expired, or an admin suspended/deleted the
  /// account): drop back to the signed-out app instead of leaving every
  /// screen failing. Guarded because signOut() itself calls the API.
  void _endRejectedSession() {
    if (_endingSession || _user == null) return;
    _endingSession = true;
    signOut().whenComplete(() {
      _endingSession = false;
      onSessionEnded?.call();
    });
  }

  UserRole get role => _role;
  AppUser? get user => _user;
  bool get isPro => _role == UserRole.pro;
  bool get isSignedIn => _user != null;

  Future<bool> tryRestoreSession() async {
    try {
      final user = await _auth.fetchCurrentUser();
      if (user != null) {
        _user = user;
        _role = user.role;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// [role] is omitted on the normal single sign-in screen — the backend
  /// finds the account in whichever table it lives in. It's only passed on
  /// the chooser's resubmit, after the backend reports [NeedsRoleChoiceException]
  /// for an email/password pair that matches both a Client and a Worker row.
  Future<void> signIn(String email, String password, {UserRole? role}) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      _user = await _auth.signIn(email: email, password: password, role: role);
      _role = _user!.role;
    } on NeedsRoleChoiceException {
      rethrow;
    } on NeedsProfileException {
      rethrow;
    } on ApiException catch (e) {
      errorMessage = e.message;
      rethrow;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// [role] is omitted from the plain sign-in screen's Google button and
  /// supplied from the role picker, where it's already known. A brand-new
  /// Google account with no role throws [NeedsProfileException] — the
  /// caller must not swallow it, it drives the "pick a role" navigation.
  Future<void> signInWithSocial(String provider, {UserRole? role}) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (provider.toLowerCase() == 'google') {
        _user = await _auth.signInWithGoogle(role: role);
      } else {
        throw ApiException(statusCode: 501, message: "Sign in with Apple isn't available yet");
      }
      _role = _user!.role;
    } on NeedsProfileException {
      rethrow;
    } on ApiException catch (e) {
      errorMessage = e.message;
      rethrow;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Resumes a [NeedsProfileException] once the role picker has an answer —
  /// creates the profile for the Firebase user who is still signed in.
  Future<void> completeProfile({required UserRole role}) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      _user = await _auth.completeProfile(role: role);
      _role = _user!.role;
    } on ApiException catch (e) {
      errorMessage = e.message;
      rethrow;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void adopt(AppUser u) {
    _user = u;
    _role = u.role;
    notifyListeners();
  }

  /// Bumped on every sign-out; main.dart keys the per-user controllers on it so
  /// signing out rebuilds them all empty.
  int epoch = 0;

  Future<void> signOut() async {
    // Needs the session token, so it must run before _auth.signOut() clears it.
    await NotificationService().unregisterThisDevice();
    await _auth.signOut();
    _user = null;
    _role = UserRole.client;
    errorMessage = null;
    epoch++;
    notifyListeners();
  }

  /// Edit the signed-in user's display name / email / phone (Account → Edit).
  /// Saves the display name on the server, then mirrors it locally. Email and
  /// phone are not editable here: the email is the account identity and a new
  /// phone has to be verified by OTP.
  Future<void> updateProfile({required String name, String? headline, String? bio}) async {
    final trimmed = name.trim();
    await _auth.updateProfile(trimmed, headline: headline, bio: bio);
    final u = _user;
    if (u == null) return;
    _user = AppUser(
      id: u.id,
      name: trimmed,
      email: u.email,
      phone: u.phone,
      role: u.role,
      location: u.location,
      avatarUrl: u.avatarUrl,
      verificationStatus: u.verificationStatus,
      clientProfile: u.clientProfile,
      workerProfile: u.workerProfile,
      trade: (headline != null && headline.isNotEmpty) ? headline : u.trade,
      bio: bio ?? u.bio,
    );
    notifyListeners();
  }

  Future<void> updateLocation(String location) async {
    await _auth.updateLocation(location);
    if (_user != null) {
      _user = AppUser(
        id: _user!.id,
        name: _user!.name,
        email: _user!.email,
        phone: _user!.phone,
        role: _user!.role,
        location: location,
        avatarUrl: _user!.avatarUrl,
        clientProfile: _user!.clientProfile,
        workerProfile: _user!.workerProfile,
      );
      notifyListeners();
    }
  }

  Uint8List? _avatarBytes;
  Uint8List? get avatarBytes => _avatarBytes;
  /// Uploads the photo, then shows it. Throws if the upload fails so the photo
  /// is not displayed as saved when the server never got it.
  Future<void> updateAvatar(Uint8List bytes) async {
    final url = await _auth.uploadAvatar(bytes);
    if (url == null) throw Exception('Could not upload the photo. Please try again.');
    _avatarBytes = bytes;
    final u = _user;
    if (u != null) {
      _user = AppUser(
        id: u.id,
        name: u.name,
        email: u.email,
        phone: u.phone,
        role: u.role,
        location: u.location,
        avatarUrl: url,
        verificationStatus: u.verificationStatus,
        clientProfile: u.clientProfile,
        workerProfile: u.workerProfile,
        trade: u.trade,
      );
    }
    notifyListeners();
  }

  String get greetingName => _user?.firstName ?? 'there';
  String get clientInitials => _user?.initials ?? 'U';
}

/// One server-defined category group ("Home Repair", …) with its categories,
/// kept in the exact order `GET /api/categories` returned them.
class CategoryGroup {
  const CategoryGroup(this.name, this.categories);
  final String name;
  final List<ServiceCategory> categories;
}

/// Postgres stores `Category.icon` as a string — the current seed
/// (`backend/prisma/seed.ts`) uses emoji. Resolve by category name first
/// (stable), then by the seeded emoji, then a neutral fallback — never throw.
const Map<String, IconData> _categoryIconByName = {
  'plumbing': Icons.plumbing_outlined,
  'electrical': Icons.bolt_outlined,
  'carpentry': Icons.handyman_outlined,
  'ac repair': Icons.ac_unit_outlined,
  'painting': Icons.format_paint_outlined,
  'cleaning': Icons.cleaning_services_outlined,
  'lawn care': Icons.grass_outlined,
  'pest control': Icons.pest_control_outlined,
  'moving': Icons.local_shipping_outlined,
  'pet grooming': Icons.pets_outlined,
  'car mechanic': Icons.directions_car_outlined,
  'tutoring': Icons.menu_book_outlined,
};

const Map<String, IconData> _categoryIconByEmoji = {
  '🔧': Icons.plumbing_outlined,
  '⚡': Icons.bolt_outlined,
  '🪚': Icons.handyman_outlined,
  '❄️': Icons.ac_unit_outlined,
  '🎨': Icons.format_paint_outlined,
  '🧴': Icons.cleaning_services_outlined,
  '🌿': Icons.grass_outlined,
  '🐜': Icons.pest_control_outlined,
  '📦': Icons.local_shipping_outlined,
  '🐩': Icons.pets_outlined,
  '🚗': Icons.directions_car_outlined,
  '📚': Icons.menu_book_outlined,
};

IconData categoryIcon(String? name, [String? emoji]) {
  final byName = _categoryIconByName[name?.trim().toLowerCase()];
  if (byName != null) return byName;
  final byEmoji = _categoryIconByEmoji[emoji?.trim()];
  if (byEmoji != null) return byEmoji;
  return Icons.category_outlined;
}

/// Worker discovery: category groups, live worker search, server-backed
/// favourites (keyed by workerId), and the profile currently open. There is no
/// mock catalogue — an unidentified worker is [viewing] == null.
class CatalogController extends ChangeNotifier {
  CatalogController({CatalogService? catalog}) : _catalog = catalog ?? CatalogService();

  final CatalogService _catalog;

  static String _strip(Object e) => e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');

  // --- Category groups (All Categories screen, wired in A4) -------------
  List<CategoryGroup> categoryGroups = const [];
  bool isLoading = false;
  String? errorMessage;

  /// Loads `GET /api/categories` and maps it to [categoryGroups] in server
  /// order. Never throws at the widget — a failure lands in [errorMessage].
  Future<void> loadCategories() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final groups = await _catalog.fetchGroupedCategories();
      categoryGroups = groups.map((g) {
        final rawCats = g['categories'] is List ? g['categories'] as List : const [];
        final cats = rawCats.whereType<Map<String, dynamic>>().map((c) {
          final name = (c['name'] as String?) ?? '';
          final count = (c['activeWorkerCount'] as num?)?.toInt() ?? 0;
          return ServiceCategory(name, categoryIcon(name, c['icon'] as String?), pros: count, id: (c['id'] as String?) ?? name);
        }).toList();
        return CategoryGroup((g['group'] as String?) ?? '', cats);
      }).toList();
    } catch (e) {
      errorMessage = _strip(e);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // --- Live worker search (home + explore) ----------------------------
  List<Pro> searchResults = const [];
  bool isSearching = false;
  bool hasSearched = false;
  String? searchError;

  Future<void> searchWorkers({String? query}) async {
    isSearching = true;
    searchError = null;
    notifyListeners();
    try {
      searchResults = await _catalog.searchWorkers(query: query);
    } catch (e) {
      searchError = _strip(e);
    } finally {
      isSearching = false;
      hasSearched = true;
      notifyListeners();
    }
  }

  // --- Profile currently open ----------------------------------------
  Pro? _viewing;
  Pro? get viewing => _viewing;
  void view(Pro? pro) {
    _viewing = pro;
    notifyListeners();
  }

  // --- Favourites (GET/POST/DELETE /api/favourites, keyed by workerId) --
  final Set<String> _favouriteIds = {};
  List<Pro> _favouritePros = const [];
  bool isLoadingFavourites = false;
  String? favouritesError;

  List<Pro> get favourites => List.unmodifiable(_favouritePros);
  int get favouritesCount => _favouriteIds.length;
  bool isFavourite(Pro pro) => _favouriteIds.contains(pro.id);

  Future<void> loadFavourites() async {
    isLoadingFavourites = true;
    favouritesError = null;
    notifyListeners();
    try {
      final pros = await _catalog.fetchFavourites();
      _favouritePros = pros;
      _favouriteIds
        ..clear()
        ..addAll(pros.map((p) => p.id).where((id) => id.isNotEmpty));
    } catch (e) {
      favouritesError = _strip(e);
    } finally {
      isLoadingFavourites = false;
      notifyListeners();
    }
  }

  /// Optimistically toggles, then calls the API. On failure the local change
  /// is reverted so the UI never disagrees with the server. Returns the
  /// resulting state (true = now a favourite; on failure, the reverted state).
  Future<bool> toggleFavourite(Pro pro) async {
    if (pro.id.isEmpty) return _favouriteIds.contains(pro.id);
    final wasFav = _favouriteIds.contains(pro.id);

    void apply(bool makeFav) {
      if (makeFav) {
        _favouriteIds.add(pro.id);
        if (!_favouritePros.any((p) => p.id == pro.id)) {
          _favouritePros = [..._favouritePros, pro];
        }
      } else {
        _favouriteIds.remove(pro.id);
        _favouritePros = _favouritePros.where((p) => p.id != pro.id).toList();
      }
    }

    apply(!wasFav);
    favouritesError = null;
    notifyListeners();

    try {
      if (wasFav) {
        await _catalog.removeFavourite(pro.id);
      } else {
        await _catalog.addFavourite(pro.id);
      }
      return !wasFav;
    } catch (e) {
      apply(wasFav); // revert
      favouritesError = _strip(e);
      notifyListeners();
      return wasFav;
    }
  }
}

// --- Worker reviews (client→worker `Review` table) -----------------------

const List<Gradient> _reviewAvatarPalette = [
  SL.avatarTeal,
  SL.avatarPurple,
  SL.avatarOrange,
  SL.avatarGreen,
  SL.avatarPink,
  SL.avatarBlue,
];

String _reviewInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'C';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

Gradient _reviewGradient(String seed) {
  if (seed.isEmpty) return _reviewAvatarPalette.first;
  final sum = seed.codeUnits.fold<int>(0, (a, c) => a + c);
  return _reviewAvatarPalette[sum % _reviewAvatarPalette.length];
}

String _reviewWhen(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return '';
  final days = DateTime.now().difference(dt).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 30) return '${(days / 7).floor()} weeks ago';
  if (days < 365) return '${(days / 30).floor()} months ago';
  return '${(days / 365).floor()} years ago';
}

/// One row of `GET /api/workers/:id/reviews` — a client's review of the worker.
class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.authorName,
    required this.initials,
    required this.gradient,
    required this.rating,
    required this.whenLabel,
    required this.comment,
    required this.tags,
  });

  final String id;
  final String authorName;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String whenLabel;
  final String comment;
  final List<String> tags;

  /// [authorKey] is `'author'` for a row from `GET /workers/:id/reviews`
  /// (client reviewed the worker) or `'worker'` for a row from
  /// `GET /clients/:id/reviews` (worker reviewed the client).
  factory ReviewItem.fromJson(Map<String, dynamic> json, {String authorKey = 'author'}) {
    final author = (json[authorKey] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawName = (author['fullName'] as String?)?.trim() ?? '';
    final name = rawName.isEmpty ? 'Client' : rawName;
    final id = json['id'] as String? ?? '';
    return ReviewItem(
      id: id,
      authorName: name,
      initials: _reviewInitials(name),
      gradient: _reviewGradient(id.isNotEmpty ? id : name),
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      whenLabel: _reviewWhen(json['createdAt'] as String?),
      comment: (json['comment'] as String?) ?? '',
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}

/// `GET /api/workers/:id/reviews/summary` — computed server-side over ALL of a
/// worker's reviews, so it stays correct past page 1 of the list.
class ReviewSummary {
  const ReviewSummary({required this.avgRating, required this.total, required this.distribution});

  final double? avgRating;
  final int total;

  /// Star (1..5) → count. Every key 1..5 is always present.
  final Map<int, int> distribution;

  static const empty =
      ReviewSummary(avgRating: null, total: 0, distribution: {1: 0, 2: 0, 3: 0, 4: 0, 5: 0});

  factory ReviewSummary.fromJson(Map<String, dynamic> json) {
    final raw = (json['distribution'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ReviewSummary(
      avgRating: (json['avgRating'] as num?)?.toDouble(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      distribution: {for (var s = 1; s <= 5; s++) s: (raw['$s'] as num?)?.toInt() ?? 0},
    );
  }
}

/// Backs the worker-targeted reviews screen. The summary numbers come from the
/// dedicated endpoint — never computed from the fetched page.
class ReviewController extends ChangeNotifier {
  ReviewController({ReviewService? service}) : _service = service ?? ReviewService();

  final ReviewService _service;

  List<ReviewItem> reviews = const [];
  ReviewSummary summary = ReviewSummary.empty;
  bool isLoading = false;
  String? errorMessage;

  /// Loads the summary + first page of reviews for [workerId]. Never throws at
  /// the widget — a failure lands in [errorMessage] (with `Exception:` stripped).
  Future<void> load(String workerId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final rawSummary = await _service.getWorkerReviewSummary(workerId);
      final rawReviews = await _service.getWorkerReviews(workerId);
      summary = ReviewSummary.fromJson(rawSummary);
      reviews = rawReviews.map(ReviewItem.fromJson).toList();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      summary = ReviewSummary.empty;
      reviews = const [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}

/// Backs the client-targeted "reviews about me" screen — the reviews workers
/// have left about a client after completed jobs. Kept separate from
/// [ReviewController] (rather than reused with a flag) so a client viewing
/// their own reviews and a worker profile's reviews don't clobber each
/// other's state if both are ever on screen in the same session.
class ClientReviewController extends ChangeNotifier {
  ClientReviewController({ReviewService? service}) : _service = service ?? ReviewService();

  final ReviewService _service;

  List<ReviewItem> reviews = const [];
  ReviewSummary summary = ReviewSummary.empty;
  bool isLoading = false;
  String? errorMessage;

  /// Loads the summary + first page of reviews left about [clientId] by
  /// workers. Never throws at the widget — a failure lands in [errorMessage].
  Future<void> load(String clientId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final rawSummary = await _service.getClientReviewSummary(clientId);
      final rawReviews = await _service.getClientReviews(clientId);
      summary = ReviewSummary.fromJson(rawSummary);
      reviews = rawReviews.map((json) => ReviewItem.fromJson(json, authorKey: 'worker')).toList();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      summary = ReviewSummary.empty;
      reviews = const [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}

/// Signup draft carried across Role Picker → Create Account → Verify →
/// Preferences. [role] is the single source of truth for client-vs-pro
/// during signup — screens read it here, never from [SessionState]'s toggle
/// (which no longer exists; role there is only ever set post-authentication,
/// from the server's response).
class SignupController extends ChangeNotifier {
  final AuthService _auth = AuthService();
  final SignupDraft draft = SignupDraft();
  bool isCompletingSocialProfile = false;
  UserRole? role;

  /// Creates the Client/Worker profile for the Firebase user who just verified
  /// their phone and email/password.
  Future<AppUser> submit(UserRole role) => _auth.completeProfile(
        role: role,
        fullName: draft.name,
        location: draft.location,
      );
}

/// The in-flight booking draft plus the list of the client's bookings.
class BookingController extends ChangeNotifier {
  final BookingService _bookingService;

  BookingController({BookingService? bookingService, List<Booking>? initialBookings})
      : _bookingService = bookingService ?? BookingService(),
        _allBookings = initialBookings ?? [];

  List<Booking> _allBookings;
  bool isLoading = false;
  bool hasLoadedBookings = false;
  /// True for exactly one loadBookings() call after a successful submitBooking.
  /// Prevents the automatic reload in MyBookingsScreen.initState() from
  /// overwriting the locally-built Booking (which carries the correct gig price).
  bool _justSubmitted = false;
  String? errorMessage;
  BookingDraft draft = BookingDraft();

  void clear() {
    _allBookings.clear();
    hasLoadedBookings = false;
    _justSubmitted = false;
    _active = null;
    draft = BookingDraft();
    errorMessage = null;
    notifyListeners();
  }

  List<Booking> get upcomingBookings => _allBookings
      .where((b) =>
          b.status == BookingStatus.pending ||
          b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.inProgress ||
          b.status == BookingStatus.proposed)
      .toList();

  List<Booking> get pastBookings {
    final list = _allBookings
        .where((b) =>
            b.status == BookingStatus.past ||
            b.status == BookingStatus.declined ||
            b.status == BookingStatus.awaitingClientReview)
        .toList();

    list.sort((a, b) {
      // 1. Any booking awaiting review / not yet reviewed strictly prioritized at the top
      final aNeedsReview = !a.reviewed && a.status != BookingStatus.declined;
      final bNeedsReview = !b.reviewed && b.status != BookingStatus.declined;
      if (aNeedsReview && !bNeedsReview) return -1;
      if (!aNeedsReview && bNeedsReview) return 1;

      // 2. Sort by newest completion / update time first
      final aUpdated = a.updatedAt ?? a.createdAt;
      final bUpdated = b.updatedAt ?? b.createdAt;
      if (aUpdated != null && bUpdated != null) {
        final cmp = bUpdated.compareTo(aUpdated);
        if (cmp != 0) return cmp;
      } else if (aUpdated != null) {
        return -1;
      } else if (bUpdated != null) {
        return 1;
      }

      // 3. Fallback to newest scheduled appointment date
      if (a.scheduledAt != null && b.scheduledAt != null) {
        final cmp = b.scheduledAt!.compareTo(a.scheduledAt!);
        if (cmp != 0) return cmp;
      } else if (a.scheduledAt != null) {
        return -1;
      } else if (b.scheduledAt != null) {
        return 1;
      }

      // 4. Stable fallback: reverse appearance order (most recently added/fetched on top)
      final aIdx = _allBookings.indexOf(a);
      final bIdx = _allBookings.indexOf(b);
      return bIdx.compareTo(aIdx);
    });

    return list;
  }

  // Backward-compatibility getters and aliases
  List<Booking> get bookings => List.unmodifiable(_allBookings);
  List<Booking> get upcoming => upcomingBookings;
  List<Booking> get past => pastBookings;
  /// Requests waiting for the pro's answer. A booking the pro has already answered with a new
  /// time ("proposed") now waits on the client, so it is not a new request any more.
  List<Booking> get pendingRequests => _allBookings.where((b) => b.status == BookingStatus.pending).toList();
  int get requestCount => pendingRequests.length;
  List<Booking> get confirmed =>
      _allBookings.where((b) => b.status == BookingStatus.confirmed || b.status == BookingStatus.inProgress).toList();

  Booking? _active;
  Booking? get active => _active;

  final Set<String> _acceptingBookingIds = {};
  bool isAccepting(String idOrRef) {
    if (idOrRef.isEmpty) return false;
    return _acceptingBookingIds.contains(idOrRef);
  }

  final Set<String> _bookedQuoteIds = {};
  // Reviews this device has submitted. A bookings refetch that races the review
  // request returns the pre-review state; these ids keep the card from flipping
  // back to "Leave Review".
  final Set<String> _reviewedBookingIds = {};
  bool isQuoteBooked(String quoteId) {
    if (quoteId.isEmpty) return false;
    return _bookedQuoteIds.contains(quoteId) ||
        _allBookings.any((b) => b.quoteId == quoteId);
  }

  void markQuoteBooked(String quoteId) {
    if (quoteId.isNotEmpty && !_bookedQuoteIds.contains(quoteId)) {
      _bookedQuoteIds.add(quoteId);
      notifyListeners();
    }
  }

  void select(Booking b) {
    _active = b;
    notifyListeners();
  }

  void startFor(Pro pro) {
    draft = BookingDraft(pro: pro)
      ..visitFee = _feeFor(pro)
      ..repairEst = 0;
    notifyListeners();
  }

  void update(void Function(BookingDraft d) fn) {
    fn(draft);
    notifyListeners();
  }

  // Older pages of the lists whose first page loadBookings() fetches (key = endpoint path).
  final Map<String, int> _morePage = {};
  final Map<String, bool> _moreLeft = {};
  bool isLoadingMore = false;
  static const _clientUpcomingPath = '/bookings/mine';
  static const _workerPaths = [
    '/bookings/worker/mine',
    '/bookings/worker/mine?status=pending',
    '/bookings/worker/mine?status=completed',
  ];

  bool get hasMoreUpcoming => _moreLeft[_clientUpcomingPath] ?? true;

  /// "50+" when a list was cut at its first page and more may exist; the exact number otherwise.
  String capped(int n, bool more) => (more && n >= 50) ? '$n+' : '$n';
  bool get hasMoreWorker => _workerPaths.any((p) => _moreLeft[p] ?? true);

  Future<void> loadMoreUpcoming() => _loadMorePaths([_clientUpcomingPath]);
  Future<void> loadMoreWorker() => _loadMorePaths(_workerPaths);

  Future<void> _loadMorePaths(List<String> paths) async {
    if (isLoadingMore) return;
    isLoadingMore = true;
    notifyListeners();
    try {
      for (final path in paths) {
        if (_moreLeft[path] == false) continue;
        final next = (_morePage[path] ?? 1) + 1;
        final page = await _bookingService.fetchPage(path, next);
        _morePage[path] = next;
        _moreLeft[path] = page.hasMore;
        final have = _allBookings.map((b) => b.id).toSet();
        _allBookings = [..._allBookings, ...page.bookings.where((b) => !have.contains(b.id))];
      }
    } catch (_) {
      // Leave the button available so the user can retry.
    } finally {
      isLoadingMore = false;
      notifyListeners();
    }
  }

  int _pastPage = 1;
  bool hasMorePast = true;
  bool isLoadingMorePast = false;

  /// Appends the next page of older past bookings; loadBookings() keeps them (they are not in its fetch).
  Future<void> loadMorePast() async {
    if (isLoadingMorePast || !hasMorePast) return;
    isLoadingMorePast = true;
    notifyListeners();
    try {
      final page = await _bookingService.fetchPastPage(_pastPage + 1);
      _pastPage++;
      final have = _allBookings.map((b) => b.id).toSet();
      _allBookings = [..._allBookings, ...page.bookings.where((b) => !have.contains(b.id))];
      hasMorePast = page.hasMore;
    } catch (_) {
      // Leave the button available so the user can retry.
    } finally {
      isLoadingMorePast = false;
      notifyListeners();
    }
  }

  Future<void> loadBookings() async {
    // Skip the first automatic reload after a booking was just submitted.
    // The locally-built booking already has the correct gig price — the API
    // reload is skipped once so it is not overwritten before the DB write
    // has been confirmed. Subsequent navigations to MyBookings will reload.
    if (_justSubmitted) {
      _justSubmitted = false;
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final fetched = await _bookingService.fetchBookings();
      final fetchedIds = fetched.map((b) => b.id).toSet();
      final localOnly = _allBookings
          .where((b) => b.id.isNotEmpty && !fetchedIds.contains(b.id))
          .toList();
      _allBookings = [...localOnly, ...fetched];
      for (final b in _allBookings) {
        if (_reviewedBookingIds.contains(b.id)) b.reviewed = true;
      }

      hasLoadedBookings = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<WorkerAvailability> getWorkerAvailability(String workerId, String dateYmd) async {
    return await _bookingService.getWorkerAvailability(workerId, dateYmd);
  }

  void reset() {
    _allBookings = [];
    _reviewedBookingIds.clear();
    hasLoadedBookings = false;
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  int _getUsTzOffsetHours(String timeZone, DateTime date) {
    final tzLower = timeZone.toLowerCase();
    final isDst = (date.month > 3 && date.month < 11) ||
        (date.month == 3 && date.day >= 8) ||
        (date.month == 11 && date.day < 8);
    if (tzLower.contains('new_york') || tzLower.contains('eastern')) return isDst ? -4 : -5;
    if (tzLower.contains('chicago') || tzLower.contains('central')) return isDst ? -5 : -6;
    if (tzLower.contains('denver') || tzLower.contains('mountain')) return isDst ? -6 : -7;
    if (tzLower.contains('los_angeles') || tzLower.contains('pacific')) return isDst ? -7 : -8;
    if (tzLower.contains('anchorage') || tzLower.contains('alaska')) return isDst ? -8 : -9;
    if (tzLower.contains('honolulu') || tzLower.contains('hawaii')) return -10;
    return isDst ? -5 : -6;
  }

  Future<Booking> submitBooking(BookingDraft draft, {String? clientName}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final workerId = draft.pro?.id ?? '';
      if (workerId.isEmpty) {
        // A Pro without an id can't be booked; POSTing it earns a 400 from the
        // API, so fail here with a message the booking screens can show.
        throw Exception('This professional is not available for booking yet.');
      }
      final now = DateTime.now();

      DateTime scheduledDate;
      if (draft.selectedDateTime != null) {
        scheduledDate = draft.selectedDateTime!;
      } else {
        final datePart = draft.dateLabel.isNotEmpty ? draft.dateLabel : 'Tomorrow';
        final timePart = draft.timeLabel.isNotEmpty ? draft.timeLabel : '10:00 AM';

        int addDays = 1;
        if (datePart.toLowerCase().contains('today')) {
          addDays = 0;
        } else if (datePart.toLowerCase().contains('tomorrow')) {
          addDays = 1;
        }

        final timeLower = timePart.toLowerCase();
        int hour = 10;
        int minute = 0;
        final timeMatch = RegExp(r'(\d+)(?::(\d+))?').firstMatch(timePart);
        if (timeMatch != null) {
          hour = int.parse(timeMatch.group(1)!);
          if (timeMatch.group(2) != null) {
            minute = int.parse(timeMatch.group(2)!);
          }
          if (timeLower.contains('pm') && hour < 12) hour += 12;
          if (timeLower.contains('am') && hour == 12) hour = 0;
        }

        final months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
        final mIdx = months.indexWhere((m) => datePart.toLowerCase().contains(m));
        final dayMatch = RegExp(r'(\d{1,2}),?\s*(\d{4})?').firstMatch(datePart);
        if (mIdx != -1 && dayMatch != null) {
          final m = mIdx + 1;
          final d = int.parse(dayMatch.group(1)!);
          final y = dayMatch.group(2) != null ? int.parse(dayMatch.group(2)!) : now.year;
          scheduledDate = DateTime(y, m, d, hour, minute);
        } else {
          scheduledDate = DateTime(now.year, now.month, now.day + addDays, hour, minute);
        }
      }

      String? tz = draft.timeZone;
      DateTime scheduledUtc;
      if (draft.selectedDateTime != null) {
        // Already an exact instant (the time screen builds it from the worker's zone offset).
        scheduledUtc = draft.selectedDateTime!.toUtc();
      } else if (tz != null && tz.isNotEmpty) {
        if (!tz.toLowerCase().startsWith('america/') && !tz.toLowerCase().startsWith('us/')) {
          tz = 'America/Chicago';
        }
        draft.timeZone = tz;
        final offsetHours = _getUsTzOffsetHours(tz, scheduledDate);
        scheduledUtc = DateTime.utc(
          scheduledDate.year,
          scheduledDate.month,
          scheduledDate.day,
          scheduledDate.hour,
          scheduledDate.minute,
        ).subtract(Duration(hours: offsetHours));
      } else if (draft.selectedDateTime != null) {
        scheduledUtc = draft.selectedDateTime!.toUtc();
      } else {
        try {
          final tzInfo = await FlutterTimezone.getLocalTimezone();
          tz = tzInfo.identifier;
        } catch (_) {
          tz = 'America/Chicago';
        }
        if (!tz.toLowerCase().startsWith('america/') && !tz.toLowerCase().startsWith('us/')) {
          tz = 'America/Chicago';
        }
        draft.timeZone = tz;
        final offsetHours = _getUsTzOffsetHours(tz, scheduledDate);
        scheduledUtc = DateTime.utc(
          scheduledDate.year,
          scheduledDate.month,
          scheduledDate.day,
          scheduledDate.hour,
          scheduledDate.minute,
        ).subtract(Duration(hours: offsetHours));
      }
      final scheduledAtIso = scheduledUtc.toIso8601String();

      if (draft.address.trim().isEmpty) {
        throw Exception('An address is required to book a service.');
      }
      String? uploadedPhotoUrl;
      if (draft.photos.isNotEmpty) {
        try {
          uploadedPhotoUrl = await _bookingService.uploadBookingPhoto(draft.photos.first, 'booking_photo.jpg');
        } catch (_) {}
      }

      // ALWAYS create real booking in DB — never generate fake local bookings
      Booking newBooking = await _bookingService.createBooking(
        workerId: workerId,
        scheduledAt: scheduledAtIso,
        address: draft.address.trim(),
        description: draft.description.isNotEmpty
            ? draft.description
            : (draft.issueType.isNotEmpty ? draft.issueType : 'General Repair Service'),
        finalAmount: draft.total,
        gigId: draft.gigId,
        issueType: draft.issueType,
        accessNotes: draft.accessNotes,
        timeZone: tz,
        photoUrl: uploadedPhotoUrl,
        quoteId: draft.quoteId,
      );

      final finalPro = (draft.pro != null && draft.pro!.name.isNotEmpty && draft.pro!.name != 'Service Professional')
          ? draft.pro!
          : newBooking.pro;
      final cName = (clientName != null && clientName.isNotEmpty) ? clientName : newBooking.clientName;
      final totalStr = '\$${draft.total.toStringAsFixed(0)}';

      newBooking = Booking(
        id: newBooking.id,
        ref: newBooking.ref,
        pro: finalPro,
        service: draft.issueType.isNotEmpty
            ? draft.issueType
            : (newBooking.service.isNotEmpty ? newBooking.service : 'General Repair Service'),
        dateLabel: newBooking.dateLabel,
        timeLabel: newBooking.timeLabel,
        address: newBooking.address,
        total: totalStr,
        status: newBooking.status,
        description: draft.description.isNotEmpty ? draft.description : newBooking.description,
        // clientId must survive this rebuild — chat navigation call sites use it
        // as the otherUserId when a worker messages the client about this booking.
        clientId: newBooking.clientId,
        clientName: cName,
        clientInitials: _parseInitials(cName),
        scheduledAt: newBooking.scheduledAt,
        createdAt: newBooking.createdAt ?? DateTime.now(),
        updatedAt: newBooking.updatedAt ?? DateTime.now(),
        quoteId: newBooking.quoteId ?? draft.quoteId,
        gigId: newBooking.gigId ?? draft.gigId,
        issueType: newBooking.issueType ?? (draft.issueType.isNotEmpty ? draft.issueType : null),
        accessNotes: newBooking.accessNotes ?? (draft.accessNotes.isNotEmpty ? draft.accessNotes : null),
        timeZone: newBooking.timeZone ?? tz,
        cancelledBy: newBooking.cancelledBy,
        photoUrl: newBooking.photoUrl ?? uploadedPhotoUrl,
      );

      _allBookings.insert(0, newBooking);
      hasLoadedBookings = true;
      _justSubmitted = true;
      if (draft.quoteId != null && draft.quoteId!.isNotEmpty) {
        _bookedQuoteIds.add(draft.quoteId!);
      }

      return newBooking;
    } catch (e) {
      if (draft.quoteId != null &&
          (e.toString().contains('already been booked') || e.toString().contains('already booked'))) {
        _bookedQuoteIds.add(draft.quoteId!);
      }
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Booking _mergeBookings(Booking oldB, Booking newB) {
    final keepPro = (newB.pro.name.isNotEmpty && newB.pro.name != 'Service Professional')
        ? newB.pro
        : oldB.pro;
    final keepClientName = (newB.clientName.isNotEmpty && newB.clientName != 'Client')
        ? newB.clientName
        : oldB.clientName;
    final keepClientInitials = (newB.clientName.isNotEmpty && newB.clientName != 'Client')
        ? newB.clientInitials
        : oldB.clientInitials;
    // Accept/decline/cancel/complete/reschedule responses don't always echo the
    // client object back, so an empty clientId on the fresh copy means "not
    // reported", not "cleared" — fall back to what we already knew. Losing it
    // breaks the Message button on that booking's card until a full reload.
    final keepClientId = newB.clientId.isNotEmpty ? newB.clientId : oldB.clientId;

    final merged = Booking(
      id: newB.id,
      ref: newB.ref,
      pro: keepPro,
      service: newB.service,
      dateLabel: newB.dateLabel,
      timeLabel: newB.timeLabel,
      address: newB.address,
      total: newB.total,
      status: (newB.status == BookingStatus.pending && (oldB.status == BookingStatus.confirmed || oldB.status == BookingStatus.inProgress || oldB.status == BookingStatus.past))
          ? oldB.status
          : newB.status,
      description: newB.description,
      clientId: keepClientId,
      clientName: keepClientName,
      clientInitials: keepClientInitials,
      cashReceived: newB.cashReceived ?? oldB.cashReceived,
      scheduledAt: newB.scheduledAt ?? oldB.scheduledAt,
      createdAt: newB.createdAt ?? oldB.createdAt,
      updatedAt: newB.updatedAt ?? oldB.updatedAt ?? DateTime.now(),
      clientRating: newB.clientRating ?? oldB.clientRating,
      clientReviewCount: newB.clientReviewCount ?? oldB.clientReviewCount,
      quoteId: newB.quoteId ?? oldB.quoteId,
      gigId: newB.gigId ?? oldB.gigId,
      issueType: newB.issueType ?? oldB.issueType,
      accessNotes: newB.accessNotes ?? oldB.accessNotes,
      timeZone: newB.timeZone ?? oldB.timeZone,
      // Dropping this made a merged booking fall back to the phone's zone (a Friday job read as Saturday).
      zoneOffsetMinutes: newB.zoneOffsetMinutes ?? oldB.zoneOffsetMinutes,
      cancelledBy: newB.cancelledBy ?? oldB.cancelledBy,
      photoUrl: newB.photoUrl ?? oldB.photoUrl,
    );
    merged.workerRatingOfClient = newB.workerRatingOfClient ?? oldB.workerRatingOfClient;
    merged.workerReviewNote = newB.workerReviewNote ?? oldB.workerReviewNote;
    merged.workerReviewed = newB.workerReviewed || oldB.workerReviewed;
    merged.reviewed = newB.reviewed || oldB.reviewed;
    merged.proposedDate = newB.proposedDate.isNotEmpty ? newB.proposedDate : oldB.proposedDate;
    merged.proposedTime = newB.proposedTime.isNotEmpty ? newB.proposedTime : oldB.proposedTime;
    return merged;
  }

  Future<void> cancelBooking(String id) async {
    try {
      final updated = await _bookingService.cancelBooking(id);
      final idx = _allBookings.indexWhere((b) => b.id == id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
        // The detail screen reads `active`; point it at the merged copy so it sees cancelledBy.
        if (_active?.id == id) _active = _allBookings[idx];
      }
    } finally {
      notifyListeners();
    }
  }

  /// Returns false (and sets [errorMessage]) when the server refused; the
  /// caller then restores the booking's previous status.
  Future<bool> acceptBooking(String id) async {
    try {
      final updated = await _bookingService.acceptBooking(id);
      final idx = _allBookings.indexWhere((b) => (b.id.isNotEmpty && b.id == id));
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
      }
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      return false;
    } finally {
      _acceptingBookingIds.remove(id);
      final match = _allBookings.where((item) => item.id == id);
      if (match.isNotEmpty && match.first.ref.isNotEmpty) {
        _acceptingBookingIds.remove(match.first.ref);
      }
      notifyListeners();
    }
  }

  /// Returns false (and sets [errorMessage]) when the server refused.
  Future<bool> declineBooking(String id) async {
    try {
      final updated = await _bookingService.declineBooking(id);
      final idx = _allBookings.indexWhere((b) => b.id == id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
      }
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<void> completeBookingApi(String id, double finalAmount) async {
    try {
      final updated = await _bookingService.completeBooking(id, finalAmount);
      final idx = _allBookings.indexWhere((b) => b.id == id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
        _allBookings[idx].updatedAt = DateTime.now();
      }
    } finally {
      notifyListeners();
    }
  }

  // --- Worker / chat responses and compatibility helpers ---
  Future<Booking> submitRequest() async {
    return submitBooking(draft);
  }

  Future<Booking> confirm() async {
    return submitBooking(draft);
  }

  /// Optimistically confirms, then asks the server. On refusal the previous
  /// status comes back and this returns false ([errorMessage] says why).
  Future<bool> accept(Booking b) async {
    if (isAccepting(b.id) || isAccepting(b.ref)) return false;
    if (b.id.isNotEmpty) _acceptingBookingIds.add(b.id);
    if (b.ref.isNotEmpty) _acceptingBookingIds.add(b.ref);

    final prior = b.status;
    b.status = BookingStatus.confirmed;
    final idx = _allBookings.indexWhere((item) =>
        (item.id.isNotEmpty && item.id == b.id) ||
        (item.ref.isNotEmpty && item.ref == b.ref));
    if (idx != -1) {
      _allBookings[idx].status = BookingStatus.confirmed;
    }
    notifyListeners();
    if (_isLocalId(b.id)) {
      _acceptingBookingIds.remove(b.id);
      _acceptingBookingIds.remove(b.ref);
      return true;
    }
    final ok = await acceptBooking(b.id);
    if (!ok) _restoreStatus(b, prior);
    return ok;
  }

  void _restoreStatus(Booking b, BookingStatus status) {
    b.status = status;
    final idx = _allBookings.indexWhere((item) => item.id == b.id);
    if (idx != -1) _allBookings[idx].status = status;
    notifyListeners();
  }

  bool _isLocalId(String id) {
    final s = id.toLowerCase();
    return s.isEmpty || s.startsWith('b-') || s.startsWith('bk-');
  }

  /// Same contract as [accept]: false means the server refused and the booking
  /// is back to its previous status.
  Future<bool> decline(Booking b) async {
    final prior = b.status;
    b.status = BookingStatus.declined;
    final idx = _allBookings.indexWhere((item) =>
        (item.id.isNotEmpty && item.id == b.id) ||
        (item.ref.isNotEmpty && item.ref == b.ref));
    if (idx != -1) {
      _allBookings[idx].status = BookingStatus.declined;
    }
    notifyListeners();
    if (_isLocalId(b.id)) return true;
    final ok = await declineBooking(b.id);
    if (!ok) _restoreStatus(b, prior);
    return ok;
  }

  /// Shows the booking as cancelled at once. Returns false (status restored) when the
  /// server refused, so the caller can say so instead of claiming it was cancelled.
  Future<bool> cancel(Booking b) async {
    final prior = b.status;
    b.status = BookingStatus.declined;
    final idx = _allBookings.indexWhere((item) =>
        (item.id.isNotEmpty && item.id == b.id) ||
        (item.ref.isNotEmpty && item.ref == b.ref));
    if (idx != -1) {
      _allBookings[idx].status = BookingStatus.declined;
    }
    notifyListeners();
    if (_isLocalId(b.id)) return true;
    try {
      await cancelBooking(b.id);
      return true;
    } catch (_) {
      _restoreStatus(b, prior);
      return false;
    }
  }

  /// Worker proposes a new time. [when] is the real chosen date + time; the two
  /// display strings on the booking are derived from it for rendering only.
  /// Returns true when the proposal was accepted by the server (or the booking
  /// is local-only with nothing to send).
  Future<bool> propose(Booking b, DateTime when) async {
    final priorStatus = b.status;
    b.proposedDate = _fmtProposedDate(when);
    b.proposedTime = _fmtProposedTime(when);
    b.status = BookingStatus.proposed;
    notifyListeners();
    if (b.id.isEmpty) return true;
    // The picker's wall clock is the worker's, so convert with the booking's
    // zone offset instead of the phone's zone.
    final offset = b.zoneOffsetMinutes;
    final instant = offset == null
        ? when.toUtc()
        : DateTime.utc(when.year, when.month, when.day, when.hour, when.minute)
            .subtract(Duration(minutes: offset));
    return proposeRescheduleApi(b, instant.toIso8601String(), rollbackTo: priorStatus);
  }

  /// Client accepts the worker's proposed time. Returns true on success.
  Future<bool> acceptProposal(Booking b) => acceptRescheduleApi(b);

  /// Client declines the worker's proposed time. This does NOT cancel the
  /// booking — it drops the proposal and leaves the booking pending on its
  /// original time, matching POST /bookings/:id/decline-reschedule.
  Future<bool> declineProposal(Booking b) async {
    final priorStatus = b.status;
    final priorDate = b.proposedDate;
    final priorTime = b.proposedTime;
    b.proposedDate = '';
    b.proposedTime = '';
    b.status = BookingStatus.pending;
    notifyListeners();
    if (b.id.isEmpty) return true;
    try {
      await _bookingService.declineReschedule(b.id);
      errorMessage = null;
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      b.status = priorStatus;
      b.proposedDate = priorDate;
      b.proposedTime = priorTime;
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Sends the worker's reschedule proposal to the server. On failure the
  /// optimistic change made by [propose] is rolled back to [rollbackTo] and
  /// [errorMessage] is set; returns whether the call succeeded.
  Future<bool> proposeRescheduleApi(Booking b, String proposedAtIso,
      {required BookingStatus rollbackTo}) async {
    try {
      final updated = await _bookingService.proposeReschedule(b.id, proposedAtIso);
      final idx = _allBookings.indexWhere((x) => x.id == b.id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
      }
      errorMessage = null;
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      b.status = rollbackTo;
      b.proposedDate = '';
      b.proposedTime = '';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Confirms the client's acceptance of a reschedule with the server. The
  /// optimistic mutation happens here so a failure can restore every field it
  /// touched; returns whether the call succeeded.
  Future<bool> acceptRescheduleApi(Booking b) async {
    final priorStatus = b.status;
    final priorProposedDate = b.proposedDate;
    final priorProposedTime = b.proposedTime;
    final priorDateLabel = b.dateLabel;
    final priorTimeLabel = b.timeLabel;

    if (b.proposedDate.isNotEmpty) b.dateLabel = b.proposedDate;
    if (b.proposedTime.isNotEmpty) b.timeLabel = b.proposedTime;
    b.proposedDate = '';
    b.proposedTime = '';
    b.status = BookingStatus.confirmed;
    notifyListeners();

    if (b.id.isEmpty) {
      errorMessage = null;
      return true;
    }
    try {
      final updated = await _bookingService.acceptReschedule(b.id);
      final idx = _allBookings.indexWhere((x) => x.id == b.id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
      }
      errorMessage = null;
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      b.status = priorStatus;
      b.proposedDate = priorProposedDate;
      b.proposedTime = priorProposedTime;
      b.dateLabel = priorDateLabel;
      b.timeLabel = priorTimeLabel;
      return false;
    } finally {
      notifyListeners();
    }
  }

  static const List<String> _weekdayAbbr = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const List<String> _monthAbbr = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "Sat, Aug 15" — the reschedule cards' date style. Rendering only; the real
  /// value sent to the server is the [DateTime] passed to [propose].
  static String _fmtProposedDate(DateTime d) =>
      '${_weekdayAbbr[d.weekday - 1]}, ${_monthAbbr[d.month - 1]} ${d.day}';

  /// "3:30 PM" — the reschedule cards' time style. Rendering only.
  static String _fmtProposedTime(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> startJob(Booking b) async {
    if (b.id.isNotEmpty) {
      final updated = await _bookingService.startBooking(b.id);
      final idx = _allBookings.indexWhere((item) => item.id == b.id);
      if (idx != -1) {
        _allBookings[idx] = _mergeBookings(_allBookings[idx], updated);
      } else {
        b.status = BookingStatus.inProgress;
      }
      notifyListeners();
    } else {
      b.status = BookingStatus.inProgress;
      notifyListeners();
    }
  }

  Future<void> workerComplete(Booking b,
      {required double cashReceived, required int rating, required String note, List<String> tags = const []}) async {
    final amt = cashReceived > 0 ? cashReceived : (double.tryParse(b.total.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 75);
    if (b.id.isNotEmpty) {
      await completeBookingApi(b.id, amt);
      try {
        await _bookingService.submitWorkerReview(b.id, rating: rating, tags: tags, comment: note);
      } catch (_) {}
    }
    b.cashReceived = cashReceived;
    b.workerRatingOfClient = rating;
    b.workerReviewNote = note;
    b.workerReviewed = true;
    b.updatedAt = DateTime.now();
    if (b.status != BookingStatus.past) {
      b.status = b.reviewed ? BookingStatus.past : BookingStatus.awaitingClientReview;
    }
    notifyListeners();
  }

  Future<void> submitClientReview(Booking b,
      {required int rating, List<String> tags = const [], String? comment}) async {
    final prevReviewed = b.reviewed;
    final prevStatus = b.status;
    b.status = BookingStatus.past;
    b.reviewed = true;
    b.updatedAt = DateTime.now();

    final idx = _allBookings.indexWhere((item) => (item.id.isNotEmpty && item.id == b.id) || item.ref == b.ref);
    if (idx != -1) {
      _allBookings[idx].status = BookingStatus.past;
      _allBookings[idx].reviewed = true;
      _allBookings[idx].updatedAt = DateTime.now();
    }
    notifyListeners();

    if (b.id.isNotEmpty) {
      try {
        await _bookingService.submitReview(b.id, rating: rating, tags: tags, comment: comment);
        _reviewedBookingIds.add(b.id);
        for (final item in _allBookings) {
          if (item.id == b.id) item.reviewed = true;
        }
        notifyListeners();
      } catch (e) {
        b.reviewed = prevReviewed;
        b.status = prevStatus;
        if (idx != -1) {
          _allBookings[idx].reviewed = prevReviewed;
          _allBookings[idx].status = prevStatus;
        }
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Convenience wrapper for callers that don't need to collect review
  /// details up front (defaults to a positive review). UI screens that
  /// collect real rating/tags/comment input call [submitClientReview] directly.
  void completeAndReview(Booking b, {int rating = 5, List<String> tags = const [], String? comment}) {
    submitClientReview(b, rating: rating, tags: tags, comment: comment ?? 'Work completed successfully.');
  }

  static double _feeFor(Pro pro) =>
      double.tryParse(pro.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 75;
}

/// The in-flight job draft plus posted jobs history (wired to database backend).
class JobController extends ChangeNotifier {
  final JobService _service = JobService();
  JobDraft _draft = JobDraft();
  JobPost? _current;

  List<JobPost> _myPosts = [];
  List<JobPost> _boardJobs = [];
  bool isLoading = false;
  bool hasLoadedMyPosts = false;
  bool hasLoadedBoardJobs = false;
  String? errorMessage;

  JobDraft get draft => _draft;
  JobPost? get current => _current ?? (_myPosts.isNotEmpty ? _myPosts.first : (_boardJobs.isNotEmpty ? _boardJobs.first : null));
  List<JobPost> get posts => List.unmodifiable(_myPosts);
  List<JobPost> get myPosts => List.unmodifiable(_myPosts);
  List<JobPost> get boardJobs => List.unmodifiable(_boardJobs);

  void select(JobPost job) {
    _current = job;
    notifyListeners();
  }

  void reset() {
    _draft = JobDraft();
    _myPosts.clear();
    _boardJobs.clear();
    hasLoadedMyPosts = false;
    hasLoadedBoardJobs = false;
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  void update(void Function(JobDraft d) fn) {
    fn(_draft);
    notifyListeners();
  }

  Future<void> loadMyJobPosts() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _myPosts = await _service.fetchMyJobPosts();
      hasLoadedMyPosts = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadJobBoard() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _boardJobs = await _service.fetchJobBoard();
      hasLoadedBoardJobs = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<JobPost?> loadJobPostDetail(String id) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final detail = await _service.fetchJobPostDetail(id);
      _current = detail;
      final idx = _myPosts.indexWhere((p) => p.id == id);
      if (idx != -1) {
        _myPosts[idx] = detail;
      }
      return detail;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<JobPost> createJobPost({
    required String categoryId,
    required String title,
    required String description,
    required String address,
    required String areaLabel,
    required String urgency,
    required String budgetMode,
    double? budgetMin,
    double? budgetMax,
    List<String>? photoUrls,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final newJob = await _service.createJobPost(
        categoryId: categoryId,
        title: title,
        description: description,
        address: address,
        areaLabel: areaLabel,
        urgency: urgency,
        budgetMode: budgetMode,
        budgetMin: budgetMin,
        budgetMax: budgetMax,
        photoUrls: photoUrls,
      );
      _current = newJob;
      _myPosts.insert(0, newJob);
      hasLoadedMyPosts = true;
      return newJob;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<JobOffer> sendOffer(
    String jobPostId, {
    required double price,
    required int estimatedMinutes,
    required String message,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final offer = await _service.sendOffer(
        jobPostId,
        price: price,
        estimatedMinutes: estimatedMinutes,
        message: message,
      );
      final idx = _boardJobs.indexWhere((j) => j.id == jobPostId);
      if (idx != -1) {
        final old = _boardJobs[idx];
        _boardJobs[idx] = JobPost(
          id: old.id,
          category: old.category,
          categoryId: old.categoryId,
          title: old.title,
          description: old.description,
          location: old.location,
          urgency: old.urgency,
          status: old.status,
          budget: old.budget,
          postedTime: old.postedTime,
          views: old.views,
          offers: old.offers + 1,
          assignedProName: old.assignedProName,
          hasOffered: true,
          offersList: old.offersList,
        );
      }
      return offer;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> acceptOffer(String offerId, {required String jobPostId}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.acceptOffer(offerId);
      final idx = _myPosts.indexWhere((p) => p.id == jobPostId);
      if (idx != -1) {
        final old = _myPosts[idx];
        _myPosts[idx] = JobPost(
          id: old.id,
          category: old.category,
          categoryId: old.categoryId,
          title: old.title,
          description: old.description,
          location: old.location,
          urgency: old.urgency,
          status: JobStatus.inProgress,
          budget: old.budget,
          postedTime: old.postedTime,
          views: old.views,
          offers: old.offers,
          assignedProName: old.assignedProName,
          hasOffered: old.hasOffered,
          offersList: old.offersList,
        );
      }
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> declineOffer(String offerId) async {
    try {
      await _service.declineOffer(offerId);
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> cancelJobPost(String id) async {
    try {
      final updated = await _service.cancelJobPost(id);
      final idx = _myPosts.indexWhere((p) => p.id == id);
      if (idx != -1) {
        _myPosts[idx] = updated;
      }
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  // Deprecated stub kept for backwards compatibility
  Future<JobPost> post() async {
    return createJobPost(
      categoryId: '00000000-0000-0000-0000-000000000000',
      title: _draft.title,
      description: _draft.description,
      address: _draft.location,
      areaLabel: 'Local Area',
      urgency: _draft.urgency == 'This week' ? 'THIS_WEEK' : (_draft.urgency == 'Flexible' ? 'FLEXIBLE' : 'ASAP'),
      budgetMode: 'OPEN_TO_QUOTES',
    );
  }
}

/// The client's saved addresses (address book). Backs the Saved Addresses
/// screen and supplies the default booking address.
class AddressController extends ChangeNotifier {
  AddressController({AddressService? service}) : _service = service ?? AddressService();

  final AddressService _service;

  List<SavedAddress> _addresses = [];
  bool isLoading = false;
  bool hasLoaded = false;
  String? errorMessage;

  List<SavedAddress> get addresses => List.unmodifiable(_addresses);

  SavedAddress? get defaultAddress {
    for (final a in _addresses) {
      if (a.isDefault) return a;
    }
    return _addresses.isNotEmpty ? _addresses.first : null;
  }

  bool _autoLoadAttempted = false;

  /// Idempotent — safe to call from build() on every rebuild. Triggers at
  /// most one automatic load attempt per controller lifetime, success or
  /// failure — otherwise a persistent failure (offline, 401, …) would retry
  /// on every rebuild forever, since a rebuild is exactly what a failed
  /// load's notifyListeners() causes. A manual pull-to-refresh should call
  /// [load] directly, which always retries regardless of this flag.
  Future<void> ensureLoaded() async {
    if (hasLoaded || isLoading || _autoLoadAttempted) return;
    _autoLoadAttempted = true;
    await load();
  }

  Future<void> reload() => load();

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final raw = await _service.getAddresses();
      _addresses = raw.map(SavedAddress.fromJson).toList();
      hasLoaded = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> add(SavedAddress address) async {
    errorMessage = null;
    try {
      final json = await _service.createAddress(
        kind: addressKindToApi(address.kind),
        label: address.label,
        line: address.line,
      );
      final saved = SavedAddress.fromJson(json);
      if (saved.isDefault) _clearDefault();
      _addresses.add(saved);
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> edit(SavedAddress a,
      {required AddressKind kind, required String label, required String line}) async {
    errorMessage = null;
    try {
      await _service.updateAddress(a.id, kind: addressKindToApi(kind), label: label, line: line);
      a.kind = kind;
      a.label = label;
      a.line = line;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> remove(SavedAddress a) async {
    errorMessage = null;
    try {
      await _service.deleteAddress(a.id);
      _addresses.remove(a);
      if (a.isDefault && _addresses.isNotEmpty) _addresses.first.isDefault = true;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> setDefault(SavedAddress a) async {
    errorMessage = null;
    try {
      await _service.setDefaultAddress(a.id);
      _clearDefault();
      a.isDefault = true;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  void _clearDefault() {
    for (final a in _addresses) {
      a.isDefault = false;
    }
  }
}

/// The worker's just-picked profile photo (headline and bio live on the server
/// and in [SessionState.user]).
class WorkerProfileController extends ChangeNotifier {
  Uint8List? avatarBytes;

  void updateAvatar(Uint8List bytes) {
    avatarBytes = bytes;
    notifyListeners();
  }
}

/// One row in the messages inbox — a view model over a single entry of
/// `GET /api/conversations` (backend `listConversations`). Not persisted
/// state: [ChatController.loadInbox] rebuilds the whole list from the server
/// on every load.
class ChatThread {
  const ChatThread({
    required this.otherUserId,
    required this.name,
    required this.initials,
    required this.gradient,
    required this.trade,
    required this.preview,
    required this.when,
    this.unread = 0,
    this.online = false,
    this.isBooking = false,
  });

  /// Id of the other participant. Handed to [Routes.chat] so the chat screen
  /// resolves (get-or-create) the same conversation.
  final String otherUserId;
  final String name;
  final String initials;
  final Gradient gradient;
  final String trade;
  final String preview;
  final String when;
  final int unread;

  /// Presence has no backend source — always false for a server-loaded thread.
  /// Do not synthesize it.
  final bool online;

  /// The schema has no conversation-to-booking link, so this is always false
  /// for a server-loaded thread. Retained only so the inbox's "Bookings"
  /// filter tab keeps compiling; that tab shows nothing until such a link
  /// exists.
  final bool isBooking;

  factory ChatThread.fromJson(Map<String, dynamic> json) {
    final other = (json['otherParticipant'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final rawName = (other['fullName'] as String?)?.trim() ?? '';
    final name = rawName.isEmpty ? 'User' : rawName;
    final id = other['id'] as String? ?? '';
    final last = (json['lastMessage'] as Map?)?.cast<String, dynamic>();
    return ChatThread(
      otherUserId: id,
      name: name,
      initials: _initialsFrom(name),
      gradient: _gradientFor(id),
      trade: (other['trade'] as String?)?.trim() ?? '',
      preview: _previewFrom(last),
      when: _whenFrom(last?['createdAt'] as String?),
      unread: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  static String _initialsFrom(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  static const List<Gradient> _palette = [
    SL.avatarTeal,
    SL.avatarPurple,
    SL.avatarOrange,
    SL.avatarGreen,
    SL.avatarPink,
    SL.avatarBlue,
  ];

  /// Deterministic: a given user id always maps to the same colour, so a
  /// person keeps one avatar colour between loads.
  static Gradient _gradientFor(String id) {
    if (id.isEmpty) return _palette.first;
    final sum = id.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return _palette[sum % _palette.length];
  }

  static String _previewFrom(Map<String, dynamic>? last) {
    if (last == null) return '';
    final content = (last['content'] as String?)?.trim() ?? '';
    if (content.isNotEmpty) return content;
    final imageUrl = (last['imageUrl'] as String?)?.trim() ?? '';
    if (imageUrl.isNotEmpty) return 'Photo';
    if (last['quote'] != null) return 'Sent a quote';
    if (last['jobOffer'] != null) return 'Sent an offer';
    if (last['appointmentRequest'] != null) return 'Proposed an appointment';
    return '';
  }

  static String _whenFrom(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfThatDay = DateTime(dt.year, dt.month, dt.day);
    final daysAgo = startOfToday.difference(startOfThatDay).inDays;
    if (daysAgo <= 0) {
      final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$hour12:$minute ${dt.hour < 12 ? 'AM' : 'PM'}';
    }
    if (daysAgo == 1) return 'Yesterday';
    if (daysAgo < 7) {
      const weekday = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return weekday[dt.weekday - 1];
    }
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}

/// Chat conversations keyed by the pro's name. Each thread is ONE shared
/// conversation (mirroring how [BookingController] holds one shared list of
/// bookings) — the client screen and the worker screen render the same
/// [ChatItem]s, just flipping which side reads as "mine". Quotes and
/// appointments are composed from the chat itself and, once accepted, become
/// a real confirmed booking via [BookingController.confirmFromChat].
class ChatController extends ChangeNotifier {
  final ChatService _chatService;
  final QuoteService _quoteService;

  ChatController({ChatService? chatService, QuoteService? quoteService})
      : _chatService = chatService ?? ChatService(),
        _quoteService = quoteService ?? QuoteService();

  String? _conversationId;
  String? _currentUserId;
  bool _isPro = false;
  List<ChatItem> _items = [];
  bool isLoading = false;
  String? errorMessage;

  // Messages older than the newest page, loaded on demand ("Load earlier messages").
  List<ChatItem> _older = [];
  int _olderPage = 1;
  bool _olderExhausted = false;
  bool isLoadingOlder = false;
  static const _pageSize = 50;

  List<ChatItem> get items => List.unmodifiable([..._older, ..._items]);

  /// True when the newest page was full and no earlier page has come back short.
  bool get hasOlder => !_olderExhausted && (_older.isNotEmpty || _items.length >= _pageSize);

  Future<void> loadOlder() async {
    final id = _conversationId;
    final userId = _currentUserId;
    if (id == null || userId == null || isLoadingOlder || !hasOlder) return;
    isLoadingOlder = true;
    notifyListeners();
    try {
      final batch = await _chatService.getMessages(id, currentUserId: userId, isPro: _isPro, page: _olderPage + 1);
      _olderPage++;
      _older = [...batch, ..._older];
      if (batch.length < _pageSize) _olderExhausted = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoadingOlder = false;
      notifyListeners();
    }
  }

  // --- Inbox (the conversation list) -----------------------------------
  // Separate from the per-conversation open()/items state above. Loaded on
  // demand from GET /api/conversations; there is no polling — a screen calls
  // loadInbox() on first build and again on pull-to-refresh.
  List<ChatThread> _threads = [];
  bool isLoadingInbox = false;
  String? inboxError;

  List<ChatThread> get threads => List.unmodifiable(_threads);

  /// Loads the conversation list. Keeps this class's no-throw convention: a
  /// failure is stripped of its `Exception:` prefix into [inboxError] rather
  /// than thrown at the widget.
  Future<void> loadInbox() async {
    isLoadingInbox = true;
    inboxError = null;
    notifyListeners();
    try {
      final raw = await _chatService.getConversations();
      _threads = raw.map(ChatThread.fromJson).toList();
    } catch (e) {
      inboxError = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoadingInbox = false;
      notifyListeners();
    }
  }

  /// Error surfaced when a send/accept/decline is attempted before [open] has
  /// successfully resolved a conversation id.
  static const String noConversationError = 'Conversation is not available yet.';

  Future<void> open(String otherUserId, {required String currentUserId, required bool isPro}) async {
    // This controller is a single app-wide instance, so the previous
    // conversation's state MUST be dropped before resolving the new one —
    // otherwise User A's messages render under User B's header for the length
    // of the round-trip, and (worse) a failed open leaves _conversationId
    // pointing at A, delivering B's next message into A's thread.
    _items = [];
    _older = [];
    _olderPage = 1;
    _olderExhausted = false;
    _conversationId = null;
    _markedRead = false;
    errorMessage = null;
    _currentUserId = currentUserId;
    _isPro = isPro;
    isLoading = true;
    notifyListeners();
    try {
      _conversationId = await _chatService.startConversation(otherUserId);
      await _loadMessages();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadMessages() async {
    final id = _conversationId;
    final userId = _currentUserId;
    if (id == null || userId == null) return;
    final before = _items.length;
    _items = await _chatService.getMessages(id, currentUserId: userId, isPro: _isPro);
    // Opening a thread reads it, and so does anything that arrives while it is
    // open. Best-effort: a failed mark-read must not break showing messages.
    if (!_markedRead || _items.length != before) {
      _markedRead = true;
      _chatService.markRead(id).catchError((_) {});
    }
  }

  bool _markedRead = false;

  Future<void> refresh() async {
    if (_conversationId == null) return;
    try {
      await _loadMessages();
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      notifyListeners();
    }
  }

  /// Records the "no conversation resolved yet" failure so the UI can surface
  /// it. Deliberately does NOT throw — these methods keep their no-throw
  /// contract for that case; callers read the returned bool instead.
  bool _failNoConversation() {
    errorMessage = noConversationError;
    notifyListeners();
    return false;
  }

  /// Returns true when the message was actually sent. False means the send was
  /// skipped because no conversation is open — [errorMessage] explains why, and
  /// the caller should keep the user's typed input rather than discard it.
  Future<bool> sendText(String text) async {
    final id = _conversationId;
    if (id == null) return _failNoConversation();
    await _chatService.sendMessage(id, text);
    await refresh();
    return true;
  }

  Future<bool> sendQuote({required double price, String? message, String? proposedAtIso}) async {
    final id = _conversationId;
    if (id == null) return _failNoConversation();
    await _quoteService.sendQuote(id, price: price, message: message, proposedAtIso: proposedAtIso);
    await refresh();
    return true;
  }

  Future<bool> acceptQuote(ChatItem item) async {
    if (_conversationId == null) return _failNoConversation();
    await _quoteService.acceptQuote(item.refId);
    await refresh();
    return true;
  }

  Future<bool> declineQuote(ChatItem item) async {
    if (_conversationId == null) return _failNoConversation();
    await _quoteService.declineQuote(item.refId);
    await refresh();
    return true;
  }

  Future<bool> sendImage(List<int> bytes, String filename) async {
    final id = _conversationId;
    if (id == null) return _failNoConversation();
    await _chatService.sendImage(id, bytes, filename);
    await refresh();
    return true;
  }

  void markQuoteBooked(String quoteId) {
    if (quoteId.isEmpty) return;
    bool changed = false;
    for (final item in _items) {
      if (item.refId == quoteId && !item.hasBooking) {
        item.hasBooking = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }
}

enum VerificationStatus { notStarted, pending, verified, rejected }

/// Maps a raw Prisma `verificationStatus` string onto the mobile enum.
/// `UNSUBMITTED`, null, and anything unrecognised fall to [notStarted].
VerificationStatus verificationStatusFromApi(String? apiValue) => switch (apiValue) {
      'PENDING' => VerificationStatus.pending,
      'APPROVED' => VerificationStatus.verified,
      'REJECTED' => VerificationStatus.rejected,
      _ => VerificationStatus.notStarted,
    };

/// Worker ID + insurance verification. Uploading both documents submits them
/// to the backend, which moves the worker to `PENDING` review. Only an admin
/// can then move them to `APPROVED` / `REJECTED` — there is no client-side
/// path to either, so a submitted worker legitimately sits at [pending] until
/// a real admin acts.
class VerificationController extends ChangeNotifier {
  VerificationController({AuthService? auth, WorkerService? workerService})
      : _auth = auth ?? AuthService(),
        _workerService = workerService ?? WorkerService();

  final AuthService _auth;
  final WorkerService _workerService;

  Uint8List? idDoc;
  Uint8List? insuranceDoc;
  VerificationStatus status = VerificationStatus.notStarted;
  String? errorMessage;

  bool get canSubmit =>
      idDoc != null &&
      insuranceDoc != null &&
      (status == VerificationStatus.notStarted || status == VerificationStatus.rejected);

  void setIdDoc(Uint8List bytes) {
    idDoc = bytes;
    notifyListeners();
  }

  void setInsuranceDoc(Uint8List bytes) {
    insuranceDoc = bytes;
    notifyListeners();
  }

  /// Adopt a server-reported status (from `/users/me` or an upload response).
  void hydrate(String? apiStatus) {
    status = verificationStatusFromApi(apiStatus);
    notifyListeners();
  }

  /// Pull the current status from `/users/me` so a fresh app launch shows what
  /// the server says rather than the in-memory default. Leaves [status]
  /// untouched on any failure.
  Future<void> loadFromServer() async {
    try {
      final user = await _auth.fetchCurrentUser();
      if (user != null) hydrate(user.verificationStatus);
    } catch (_) {}
  }

  /// Uploads both documents and adopts the `verificationStatus` the server
  /// returns (`PENDING`). On any failure: records [errorMessage] (without the
  /// `Exception:` prefix), leaves [status] unchanged, and returns false.
  Future<bool> submit() async {
    if (idDoc == null || insuranceDoc == null) return false;
    errorMessage = null;
    try {
      await _workerService.uploadGovId(idDoc!, 'gov-id.jpg');
      final serverStatus = await _workerService.uploadInsurance(insuranceDoc!, 'insurance.jpg');
      hydrate(serverStatus);
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }
}

/// Mirrors Prisma's `SubscriptionStatus` (all five values, `CANCELED` with one
/// L). A `pastDue` / `canceled` worker must never render as `active`.
enum SubscriptionStatus { inactive, trialing, active, pastDue, canceled }

SubscriptionStatus subscriptionStatusFromApi(String? apiValue) => switch (apiValue) {
      'TRIALING' => SubscriptionStatus.trialing,
      'ACTIVE' => SubscriptionStatus.active,
      'PAST_DUE' => SubscriptionStatus.pastDue,
      'CANCELED' => SubscriptionStatus.canceled,
      _ => SubscriptionStatus.inactive,
    };

/// One row of billing history (`GET /api/subscriptions/invoices`). `amount` is
/// a Prisma `Decimal`, serialised as a string.
class Invoice {
  const Invoice({
    required this.id,
    required this.amountLabel,
    required this.status,
    required this.dateLabel,
    required this.paid,
  });

  final String id;
  final String amountLabel; // "$5.00"
  final String status; // raw Prisma InvoiceStatus, e.g. "PAID"
  final String dateLabel; // "Jun 15, 2026"
  final bool paid;

  factory Invoice.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final amount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse('${rawAmount ?? ''}') ?? 0;
    final status = (json['status'] as String?)?.toUpperCase() ?? 'OPEN';
    return Invoice(
      id: (json['id'] as String?) ?? (json['stripeInvoiceId'] as String?) ?? '',
      amountLabel: '\$${amount.toStringAsFixed(2)}',
      status: status,
      dateLabel: _fmtDate(json['createdAt'] as String?),
      paid: status == 'PAID',
    );
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _fmtDate(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${_months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

/// The worker's ServLocal Pro subscription: status, billing period and invoice
/// history, all from `/api/subscriptions/*`. Payment happens on Stripe's hosted
/// pages ([openStripe]); the Stripe webhook is what moves the status, so the
/// screen calls [load] again when the app returns to the foreground.
class PaymentController extends ChangeNotifier {
  PaymentController({SubscriptionService? service})
      : _service = service ?? SubscriptionService();

  final SubscriptionService _service;

  SubscriptionStatus status = SubscriptionStatus.inactive;
  DateTime? currentPeriodEnd;
  List<Invoice> invoices = const [];
  bool isLoading = false;
  String? errorMessage;

  static const _fullMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// "July 15, 2026", or null when the server has no billing period on file.
  String? get nextBillingLabel {
    final d = currentPeriodEnd;
    if (d == null) return null;
    return '${_fullMonths[d.month - 1]} ${d.day}, ${d.year}';
  }

  void _applyPeriodEnd(Object? raw) {
    final s = raw as String?;
    currentPeriodEnd = (s == null || s.isEmpty) ? null : DateTime.tryParse(s)?.toLocal();
  }

  String _clean(Object e) => e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');

  /// Loads status + billing period + invoices. Never throws at the widget.
  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final sub = await _service.getMySubscription();
      status = subscriptionStatusFromApi(sub['subscriptionStatus'] as String?);
      _applyPeriodEnd(sub['currentPeriodEnd']);
      final raw = await _service.listInvoices();
      invoices = raw.map(Invoice.fromJson).toList();
    } catch (e) {
      errorMessage = _clean(e);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Cancels at period end. The server keeps the worker on Pro until then; the
  /// local status is moved to [SubscriptionStatus.canceled] so the screen
  /// reflects the choice immediately. Returns false (and sets [errorMessage])
  /// on the 409 "No active subscription to cancel".
  Future<bool> cancel() async {
    errorMessage = null;
    try {
      await _service.cancel();
      status = SubscriptionStatus.canceled;
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = _clean(e);
      notifyListeners();
      return false;
    }
  }

  /// Opens Stripe Checkout (start the plan) or the Billing Portal (change card,
  /// cancel) in the browser. Returns false and sets [errorMessage] when the
  /// backend or the browser launch fails.
  Future<bool> openStripe({required bool portal}) async {
    errorMessage = null;
    try {
      final url = portal ? await _service.openPortal() : await _service.startCheckout();
      final launched = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!launched) throw Exception('Could not open the browser');
      return true;
    } catch (e) {
      errorMessage = _clean(e);
      notifyListeners();
      return false;
    }
  }

  /// Development shortcut (debug builds only): sets `TRIALING` + 30 days
  /// server-side, no payment. The backend does not mount it in production.
  Future<bool> startMockTrial() async {
    errorMessage = null;
    try {
      final res = await _service.startMockTrial();
      status = subscriptionStatusFromApi(res['subscriptionStatus'] as String?);
      _applyPeriodEnd(res['currentPeriodEnd']);
      notifyListeners();
      return true;
    } catch (e) {
      errorMessage = _clean(e);
      notifyListeners();
      return false;
    }
  }
}

/// Dates the worker has blocked off (My Calendar → Block a Date), keyed by
/// their display label (e.g. "Fri, May 29").
/// Backs the worker's real calendar: blocked dates and vacation mode
/// (`/api/workers/me/blocked-dates`, `/api/workers/me/vacation-mode`).
/// [blocked] holds ISO 'YYYY-MM-DD' strings, sorted; screens format them for
/// display.
class CalendarController extends ChangeNotifier {
  CalendarController({CalendarService? service}) : _service = service ?? CalendarService();

  final CalendarService _service;

  final Set<String> _blocked = {};
  bool vacationMode = false;
  List<WorkingHoursDay> workingHours = const [];
  bool isLoading = false;
  bool hasLoaded = false;
  bool _autoLoadAttempted = false;
  String? errorMessage;

  List<String> get blocked => _blocked.toList()..sort();
  bool isBlocked(String isoDate) => _blocked.contains(isoDate);

  /// Idempotent — safe to call from build() on every rebuild. Triggers at
  /// most one automatic load attempt per controller lifetime (see
  /// AddressController.ensureLoaded for why: a persistent failure must not
  /// retry on every rebuild forever).
  Future<void> ensureLoaded() async {
    if (hasLoaded || isLoading || _autoLoadAttempted) return;
    _autoLoadAttempted = true;
    await load();
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final dates = await _service.getBlockedDates();
      final vacation = await _service.getVacationMode();
      final hours = await _service.getWorkingHours();
      _blocked
        ..clear()
        ..addAll(dates);
      vacationMode = vacation;
      workingHours = hours;
      hasLoaded = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Optimistically updates, then confirms against the API; reverts and sets
  /// [errorMessage] on failure.
  Future<bool> toggle(String isoDate) async {
    errorMessage = null;
    final wasBlocked = isBlocked(isoDate);
    if (wasBlocked) {
      _blocked.remove(isoDate);
    } else {
      _blocked.add(isoDate);
    }
    notifyListeners();
    try {
      if (wasBlocked) {
        await _service.removeBlockedDate(isoDate);
      } else {
        await _service.addBlockedDate(isoDate);
      }
      return true;
    } catch (e) {
      if (wasBlocked) {
        _blocked.add(isoDate);
      } else {
        _blocked.remove(isoDate);
      }
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> remove(String isoDate) async {
    if (!isBlocked(isoDate)) return true;
    return toggle(isoDate);
  }

  Future<bool> setVacationMode(bool enabled) async {
    errorMessage = null;
    final prev = vacationMode;
    vacationMode = enabled;
    notifyListeners();
    try {
      await _service.setVacationMode(enabled);
      return true;
    } catch (e) {
      vacationMode = prev;
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }

  /// Replaces the whole week. [days] must cover all 7 weekdays. Reverts to
  /// the previous state and sets [errorMessage] on failure.
  Future<bool> saveWorkingHours(List<WorkingHoursDay> days) async {
    errorMessage = null;
    final prev = workingHours;
    workingHours = days;
    notifyListeners();
    try {
      workingHours = await _service.setWorkingHours(days);
      notifyListeners();
      return true;
    } catch (e) {
      workingHours = prev;
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      notifyListeners();
      return false;
    }
  }
}

class EarningsController extends ChangeNotifier {
  EarningsController({EarningsService? service}) : _service = service ?? EarningsService();

  final EarningsService _service;

  EarningsSummary summary = EarningsSummary.empty;
  bool isLoading = false;
  bool hasLoaded = false;
  bool _autoLoadAttempted = false;
  String? errorMessage;

  Future<void> reload() => load();

  /// Idempotent — safe to call from build() on every rebuild. See
  /// CalendarController.ensureLoaded for why a failed load must not retry
  /// forever.
  Future<void> ensureLoaded() async {
    if (hasLoaded || isLoading || _autoLoadAttempted) return;
    _autoLoadAttempted = true;
    await load();
  }

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      summary = await _service.getEarnings();
      hasLoaded = true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}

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
  bool hasLoadedMyGigs = false;
  bool hasLoadedBrowseGigs = false;
  String? errorMessage;

  List<ServiceGig> get myGigs => List.unmodifiable(_myGigs);
  List<ServiceGig> get browseGigs => List.unmodifiable(_browseGigs);
  List<String> get categoryNames => _categoryMap.keys.where((k) => k.isNotEmpty && k[0] == k[0].toUpperCase()).toList();

  Future<void> loadCategories() async {
    try {
      final cats = await _catalogService.fetchCategories();
      final Map<String, String> map = {};
      for (final c in cats) {
        if (c['name'] is String && c['id'] is String) {
          final name = c['name'] as String;
          final id = c['id'] as String;
          map[name] = id;
          map[name.toLowerCase()] = id;
        }
      }
      _categoryMap = map;
      notifyListeners();
    } catch (_) {}
  }

  String? getCategoryId(String categoryName) {
    final direct = _categoryMap[categoryName] ?? _categoryMap[categoryName.toLowerCase()];
    if (direct != null) return direct;
    final lower = categoryName.toLowerCase();
    for (final entry in _categoryMap.entries) {
      if (entry.key.contains(lower) || lower.contains(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  void reset() {
    _myGigs = [];
    _browseGigs = [];
    hasLoadedMyGigs = false;
    hasLoadedBrowseGigs = false;
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> loadMyGigs() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _myGigs = await _gigService.getMyGigs();
      hasLoadedMyGigs = true;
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
      final catId = categoryName != null ? getCategoryId(categoryName) : null;
      _browseGigs = await _gigService.fetchGigs(categoryId: catId, query: query);
      hasLoadedBrowseGigs = true;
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
    String? turnaround,
    List<String>? whatsIncluded,
    List<String>? photoUrls,
  }) async {
    var categoryId = getCategoryId(categoryName);
    if (categoryId == null) {
      await loadCategories();
      categoryId = getCategoryId(categoryName);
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
      turnaround: turnaround,
      whatsIncluded: whatsIncluded,
      photoUrls: photoUrls,
    );

    _myGigs.insert(0, newGig);
    notifyListeners();
    return newGig;
  }

  Future<ServiceGig> updateGig({
    required String id,
    String? categoryName,
    String? title,
    String? description,
    double? price,
    String? priceType,
    String? turnaround,
    List<String>? whatsIncluded,
    List<String>? photoUrls,
  }) async {
    final Map<String, dynamic> data = {};
    if (title != null) data['title'] = title;
    if (description != null) data['description'] = description;
    if (price != null) data['price'] = price;
    if (turnaround != null) data['turnaround'] = turnaround;
    if (whatsIncluded != null) data['whatsIncluded'] = whatsIncluded;
    if (priceType != null) {
      data['priceType'] = switch (priceType) {
        'Hourly' => 'HOURLY',
        'Visit Fee' => 'STARTING_AT',
        _ => 'FIXED',
      };
    }
    if (categoryName != null) {
      final categoryId = getCategoryId(categoryName);
      if (categoryId != null) data['categoryId'] = categoryId;
    }
    if (photoUrls != null) data['photoUrls'] = photoUrls;

    final updated = await _gigService.updateGig(id, data);
    final idx = _myGigs.indexWhere((g) => g.id == id);
    if (idx != -1) {
      _myGigs[idx] = updated;
      notifyListeners();
    }
    return updated;
  }

  Future<void> setGigActive(ServiceGig gig, bool active) async {
    final updated = await _gigService.updateGig(gig.id, {'active': active});
    final idx = _myGigs.indexWhere((g) => g.id == gig.id);
    if (idx != -1) {
      _myGigs[idx] = updated;
      notifyListeners();
    }
  }

  Future<void> toggleGigActive(ServiceGig gig) async {
    await setGigActive(gig, !gig.isActive);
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


/// The signed-in user's notification feed, plus push registration. Feed items
/// come from the backend (`/notifications`); the bell badge reads [unreadCount].
class NotificationController extends ChangeNotifier {
  NotificationController({NotificationService? service}) : _service = service ?? NotificationService();

  final NotificationService _service;
  StreamSubscription<dynamic>? _pushSub;

  List<AppNotification> items = const [];
  bool isLoading = false;
  String? errorMessage;

  int get unreadCount => items.where((n) => !n.read).length;

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      items = await _service.list();
    } catch (e) {
      errorMessage = e is ApiException ? e.message : 'Could not load notifications';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Marks one notification read (optimistic, rolled back if the server refuses).
  Future<void> markRead(AppNotification n) async {
    if (n.read) return;
    final before = items;
    items = [
      for (final x in items)
        x.id == n.id
            ? AppNotification(
                id: x.id, type: x.type, title: x.title, body: x.body, createdAt: x.createdAt, read: true, data: x.data)
            : x,
    ];
    notifyListeners();
    try {
      await _service.markRead(n.id);
    } catch (_) {
      items = before;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    final before = items;
    items = [
      for (final n in items)
        AppNotification(
            id: n.id, type: n.type, title: n.title, body: n.body, createdAt: n.createdAt, read: true, data: n.data),
    ];
    notifyListeners();
    try {
      await _service.markAllRead();
    } catch (_) {
      items = before; // the server still has them unread — don't pretend otherwise
      notifyListeners();
    }
  }

  /// Registers this phone for push and refreshes the feed whenever a push
  /// arrives while the app is open. Best-effort: no push still leaves the feed.
  Future<void> startPush() async {
    try {
      await _service.registerThisDevice();
      _pushSub ??= _service.onForegroundMessage.listen((_) => load());
    } catch (_) {}
    await load();
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    super.dispose();
  }
}
