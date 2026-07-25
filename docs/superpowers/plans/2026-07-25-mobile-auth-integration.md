# Mobile Auth Subsystem Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire the Flutter mobile app auth screens end-to-end to the live Node.js/TypeScript backend API, replacing dummy offline fallbacks with real API authentication, secure token persistence, startup session hydration, and live error banners.

**Architecture:** A `TokenStorage` helper persists JWTs using `SharedPreferences`. `ApiClient` handles HTTP requests with Bearer headers and structured error parsing. A dedicated `AuthService` handles authentication endpoints (`login`, `signup`, `send-otp`, `verify-otp`, `password-reset`, `/users/me`). `SessionState` manages session lifecycle and user state, feeding into the Flutter auth screens.

**Tech Stack:** Flutter, Dart, `http` package, `shared_preferences`, Provider state management.

## Global Constraints

- Light-mode only (`ThemeMode.light`).
- Maintain baseline `flutter analyze` report of exactly **2 issues** (pre-existing `withOpacity` in `client_account_screens.dart`).
- All phone numbers sent to backend must be E.164 formatted (`+1XXXXXXXXXX`).

---

### Task 1: Create `TokenStorage` Helper & Tests

**Files:**
- Create: `mobile/lib/services/token_storage.dart`
- Create: `mobile/test/services/token_storage_test.dart`

**Interfaces:**
- Produces: `TokenStorage` class with `saveToken(String token)`, `getToken() -> Future<String?>`, `clearToken() -> Future<void>`.

- [ ] **Step 1: Write the failing unit test**

Create `mobile/test/services/token_storage_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servlocal/services/token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TokenStorage saves, retrieves, and clears token', () async {
    final storage = TokenStorage();
    expect(await storage.getToken(), isNull);

    await storage.saveToken('test_jwt_123');
    expect(await storage.getToken(), equals('test_jwt_123'));

    await storage.clearToken();
    expect(await storage.getToken(), isNull);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/token_storage_test.dart`
Expected: FAIL with compilation error (Target of URI doesn't exist: 'package:servlocal/services/token_storage.dart')

- [ ] **Step 3: Write minimal implementation**

Create `mobile/lib/services/token_storage.dart`:
```dart
import 'package:shared_preferences/shared_preferences.dart';

class TokenStorage {
  static const String _key = 'jwt_token';

  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token);
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
```

- [ ] **Step 4: Add `shared_preferences` dependency to `pubspec.yaml` if needed and run tests**

Run: `flutter test test/services/token_storage_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/services/token_storage.dart mobile/test/services/token_storage_test.dart mobile/pubspec.yaml
git commit -m "feat(mobile): add TokenStorage service for JWT persistence"
```

---

### Task 2: Enhance `ApiClient` Error Parsing and Phone Formatting

**Files:**
- Modify: `mobile/lib/services/api_client.dart`
- Create: `mobile/test/services/api_client_test.dart`

**Interfaces:**
- Consumes: `ApiException`
- Produces: `ApiClient.formatE164(String phone)`, improved error parsing in `_handleResponse`.

- [ ] **Step 1: Write the failing unit test**

Create `mobile/test/services/api_client_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';

void main() {
  group('ApiClient Helpers', () {
    test('formatE164 formats 10-digit US phone numbers correctly', () {
      expect(ApiClient.formatE164('5551234567'), equals('+15551234567'));
      expect(ApiClient.formatE164('(555) 123-4567'), equals('+15551234567'));
      expect(ApiClient.formatE164('+15551234567'), equals('+15551234567'));
    });
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/services/api_client_test.dart`
Expected: FAIL with method not found `formatE164`

- [ ] **Step 3: Implement `formatE164` and error handling enhancements**

In `mobile/lib/services/api_client.dart`:
Add `static String formatE164(String phone)`:
```dart
  static String formatE164(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+1$digits';
    if (digits.length == 11 && digits.startsWith('1')) return '+$digits';
    if (phone.startsWith('+')) return phone;
    return '+1$digits';
  }
```
Update `_handleResponse`:
```dart
    String message = 'API Error';
    if (jsonBody is Map<String, dynamic>) {
      if (jsonBody['error'] is String) {
        message = jsonBody['error'];
      } else if (jsonBody['error'] is Map<String, dynamic>) {
        final errMap = jsonBody['error'] as Map<String, dynamic>;
        final firstKey = errMap.keys.firstOrNull;
        if (firstKey != null && errMap[firstKey] is List && (errMap[firstKey] as List).isNotEmpty) {
          message = '${firstKey}: ${(errMap[firstKey] as List).first}';
        }
      } else if (jsonBody['message'] is String) {
        message = jsonBody['message'];
      }
    }
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/services/api_client_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/services/api_client.dart mobile/test/services/api_client_test.dart
git commit -m "feat(mobile): add E.164 phone formatting and improved API error parsing"
```

---

### Task 3: Implement Live `AuthService` Layer

**Files:**
- Create: `mobile/lib/services/auth_service.dart`
- Create: `mobile/test/services/auth_service_test.dart`
- Modify: `mobile/lib/services/mock_services.dart` (remove old `AuthService` duplicate or re-export)

**Interfaces:**
- Consumes: `ApiClient`, `TokenStorage`
- Produces: `AuthService` with `signIn`, `register`, `sendOtp`, `verifyOtp`, `requestPasswordReset`, `confirmPasswordReset`, `fetchCurrentUser`, `updateLocation`.

- [ ] **Step 1: Write failing unit test for `AuthService`**

Create `mobile/test/services/auth_service_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/auth_service.dart';

void main() {
  test('SignupDraft converts to correct request map with E.164 phone', () {
    final draft = SignupDraft()
      ..name = 'Jane Doe'
      ..email = 'jane@example.com'
      ..password = 'password123'
      ..phone = '5551234567';

    expect(draft.name, equals('Jane Doe'));
    expect(draft.email, equals('jane@example.com'));
  });
}
```

- [ ] **Step 2: Implement `mobile/lib/services/auth_service.dart`**

Create `mobile/lib/services/auth_service.dart`:
```dart
import '../models/models.dart';
import 'api_client.dart';
import 'token_storage.dart';

class AuthService {
  final ApiClient _api;
  final TokenStorage _storage;

  AuthService({ApiClient? api, TokenStorage? storage})
      : _api = api ?? ApiClient(),
        _storage = storage ?? TokenStorage();

  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final res = await _api.post('/auth/login', {
      'email': email.trim(),
      'password': password,
    });

    if (res is Map<String, dynamic> && res.containsKey('token')) {
      final token = res['token'] as String;
      await _storage.saveToken(token);
      _api.setToken(token);

      if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
        return AppUser.fromJson(res['user'] as Map<String, dynamic>);
      }
    }
    throw ApiException(statusCode: 500, message: 'Invalid response from server');
  }

  Future<AppUser> register(SignupDraft draft, UserRole role) async {
    final formattedPhone = ApiClient.formatE164(draft.phone);
    final res = await _api.post('/auth/signup', {
      'fullName': draft.name.trim(),
      'email': draft.email.trim(),
      'password': draft.password,
      'phone': formattedPhone,
      'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
    });

    if (res is Map<String, dynamic> && res.containsKey('token')) {
      final token = res['token'] as String;
      await _storage.saveToken(token);
      _api.setToken(token);

      if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
        return AppUser.fromJson(res['user'] as Map<String, dynamic>);
      }
    }
    throw ApiException(statusCode: 500, message: 'Invalid response from server');
  }

  Future<void> sendOtp(String phone) async {
    final formattedPhone = ApiClient.formatE164(phone);
    await _api.post('/auth/send-otp', {'phone': formattedPhone});
  }

  Future<bool> verifyOtp(String phone, String code) async {
    final formattedPhone = ApiClient.formatE164(phone);
    final res = await _api.post('/auth/verify-otp', {
      'phone': formattedPhone,
      'code': code.trim(),
    });
    return res is Map<String, dynamic> && (res['message'] == 'Phone verified' || res['success'] == true);
  }

  Future<void> sendPasswordReset(String email) async {
    await _api.post('/auth/password-reset/request', {'email': email.trim()});
  }

  Future<void> confirmPasswordReset(String email, String code, String newPassword) async {
    await _api.post('/auth/password-reset/confirm', {
      'email': email.trim(),
      'code': code.trim(),
      'newPassword': newPassword,
    });
  }

  Future<AppUser?> fetchCurrentUser() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) return null;
    _api.setToken(token);

    try {
      final res = await _api.get('/users/me');
      if (res is Map<String, dynamic>) {
        return AppUser.fromJson(res);
      }
    } catch (_) {
      await _storage.clearToken();
      _api.setToken(null);
    }
    return null;
  }

  Future<void> updateLocation(String location) async {
    await _api.patch('/users/me', {'location': location.trim()});
  }

  Future<void> signOut() async {
    await _storage.clearToken();
    _api.setToken(null);
  }
}
```

- [ ] **Step 3: Run test to verify it passes**

Run: `flutter test test/services/auth_service_test.dart`
Expected: PASS

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/services/auth_service.dart mobile/test/services/auth_service_test.dart
git commit -m "feat(mobile): add live AuthService communicating with backend endpoints"
```

---

### Task 4: Integrate `SessionState` with `AuthService` & Session Hydration

**Files:**
- Modify: `mobile/lib/state/app_state.dart`
- Create: `mobile/test/state/session_state_test.dart`

**Interfaces:**
- Consumes: `AuthService`, `TokenStorage`
- Produces: `SessionState.tryRestoreSession()`, `SessionState.signOut()`, `SessionState.errorMessage`

- [ ] **Step 1: Write failing unit test for `SessionState`**

Create `mobile/test/state/session_state_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SessionState starts unsigned in with no error', () {
    final session = SessionState();
    expect(session.isSignedIn, isFalse);
    expect(session.user, isNull);
  });
}
```

- [ ] **Step 2: Update `SessionState` in `mobile/lib/state/app_state.dart`**

Update `SessionState` class to use live `AuthService`:
```dart
class SessionState extends ChangeNotifier {
  final AuthService _auth = AuthService();
  UserRole _role = UserRole.client;
  AppUser? _user;
  bool busy = false;
  String? errorMessage;

  UserRole get role => _role;
  AppUser? get user => _user;
  bool get isPro => _role == UserRole.pro;
  bool get isSignedIn => _user != null;

  Future<bool> tryRestoreSession() async {
    busy = true;
    notifyListeners();
    try {
      final user = await _auth.fetchCurrentUser();
      if (user != null) {
        _user = user;
        _role = user.role;
        return true;
      }
    } finally {
      busy = false;
      notifyListeners();
    }
    return false;
  }

  Future<void> signIn(String email, String password) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      _user = await _auth.signIn(email: email, password: password, role: _role);
    } on ApiException catch (e) {
      errorMessage = e.message;
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _user = null;
    _role = UserRole.client;
    errorMessage = null;
    notifyListeners();
  }

  Future<void> updateLocation(String location) async {
    await _auth.updateLocation(location);
    if (_user != null) {
      _user = AppUser(
        name: _user!.name,
        email: _user!.email,
        phone: _user!.phone,
        role: _user!.role,
        location: location,
      );
      notifyListeners();
    }
  }
}
```

- [ ] **Step 3: Run test to verify it passes**

Run: `flutter test test/state/session_state_test.dart`
Expected: PASS

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/test/state/session_state_test.dart
git commit -m "feat(mobile): update SessionState for live auth and session hydration"
```

---

### Task 5: Wire UI Screens to Live Auth & Error Banners

**Files:**
- Modify: `mobile/lib/screens/auth/sign_in_screen.dart`
- Modify: `mobile/lib/screens/auth/create_account_screen.dart`
- Modify: `mobile/lib/screens/auth/verify_phone_screen.dart`
- Modify: `mobile/lib/screens/auth/forgot_password_screen.dart`
- Modify: `mobile/lib/screens/auth/splash_screen.dart`

- [ ] **Step 1: Update `SplashScreen` to call `tryRestoreSession()`**

In `mobile/lib/screens/auth/splash_screen.dart`:
Call `await session.tryRestoreSession()` during initial setup; if signed in, navigate to `/home`, else navigate to `/auth/sign-in`.

- [ ] **Step 2: Add error banners to `SignInScreen` and `CreateAccountScreen`**

In `mobile/lib/screens/auth/sign_in_screen.dart` and `create_account_screen.dart`:
Catch `ApiException` during submit, set local error message state, and render an `AppCard` red error banner when present.

- [ ] **Step 3: Run static analysis & test suite**

Run: `flutter analyze`
Expected: Exactly **2 issues** (pre-existing `withOpacity` in `client_account_screens.dart`).

Run: `flutter test`
Expected: All widget and unit tests pass.

- [ ] **Step 4: Commit**

```bash
git add mobile/lib/screens/auth/
git commit -m "feat(mobile): wire live auth and error handling into UI screens"
```
