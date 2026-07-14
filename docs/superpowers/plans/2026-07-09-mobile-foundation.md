# Mobile Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up a runnable Flutter app (`mobile/`) with navigation, theming, and an API/session layer wired end-to-end against the real backend, provable by booting the app and seeing a successful `GET /health` call, with no real feature screens yet.

**Architecture:** Feature-first Flutter app. Riverpod (`Notifier`/`NotifierProvider`, no code generation) holds auth session state; go_router handles navigation with a centralized `redirect` callback that reacts to that state; dio (with an auth interceptor) is the HTTP client; flutter_secure_storage persists the JWT.

**Tech Stack:** Flutter 3.35 / Dart 3.9 (already installed), flutter_riverpod, go_router, dio, flutter_secure_storage, mocktail (dev/test only).

Design spec: `docs/superpowers/specs/2026-07-09-mobile-foundation-design.md`.

## Global Constraints

- State management: Riverpod (`flutter_riverpod`), no `riverpod_generator`/`build_runner`.
- Routing: go_router, with auth-gated `redirect`.
- API client: dio + hand-written repositories (only the auth interceptor exists in Foundation; per-subsystem repositories come in later sub-projects).
- Token storage: flutter_secure_storage, wrapped behind a `TokenStorage` class — nothing else touches `FlutterSecureStorage` directly.
- Project structure: feature-first (`lib/features/<name>/`), shared plumbing under `lib/core/`.
- Platforms: Android and iOS both.
- API base URL: `String.fromEnvironment('API_BASE_URL', ...)`, set via `--dart-define` at run/build time. No hardcoded prod/staging URLs — a local-dev fallback default is allowed (see Task 4).
- Testing: smoke-level only (app boots, router redirect logic, secure-storage round-trip, auth-header interceptor). No feature-level tests in this plan.
- Deviation from spec, called out explicitly: the spec's design-system note mentions the prototype's Inter font family. This plan does **not** add a fonts package (`google_fonts` fetches at runtime over the network, which is flaky inside `flutter test` and was never agreed to in the brainstorm — only riverpod/go_router/dio/flutter_secure_storage were). Foundation ships Material 3's default type scale; binding the real Inter font (via bundled local `.ttf` assets, not a CDN) is deferred to whichever later sub-project builds the first real screens.

---

### Task 1: Scaffold Flutter project & dependencies

**Files:**
- Create: `mobile/` (entire Flutter project via `flutter create`)
- Modify: `mobile/pubspec.yaml` (dependencies)

**Interfaces:**
- Produces: a Flutter project named `mobile` (package imports as `package:mobile/...`) with `flutter_riverpod`, `go_router`, `dio`, `flutter_secure_storage` as runtime deps and `mocktail` as a dev dep.

- [ ] **Step 1: Create the Flutter project**

Run from the repo root (`e:\Saad\ServiceProvider App`):

```bash
flutter create mobile --org com.servlocal --platforms=android,ios
```

Expected: creates `mobile/` with a runnable default counter-app template. Project name defaults to `mobile` (taken from the directory name).

- [ ] **Step 2: Add runtime dependencies**

```bash
cd mobile && flutter pub add flutter_riverpod go_router dio flutter_secure_storage
```

Expected: `pubspec.yaml` updated, output ends with "Changed 4 dependencies!" (plus their transitive deps), no errors.

- [ ] **Step 3: Add the test-only dependency**

```bash
cd mobile && flutter pub add --dev mocktail
```

- [ ] **Step 4: Verify the toolchain works before writing any app code**

```bash
cd mobile && flutter test
```

Expected: PASS — the default `test/widget_test.dart` counter test that ships with `flutter create`.

- [ ] **Step 5: Commit**

```bash
git add mobile/
git commit -m "chore: scaffold Flutter mobile project with core dependencies"
```

---

### Task 2: Token storage wrapper

**Files:**
- Create: `mobile/lib/core/storage/token_storage.dart`
- Test: `mobile/test/core/storage/token_storage_test.dart`

**Interfaces:**
- Consumes: `FlutterSecureStorage` (from the `flutter_secure_storage` package).
- Produces: `class TokenStorage { TokenStorage(FlutterSecureStorage storage); Future<String?> readToken(); Future<void> writeToken(String token); Future<void> clearToken(); }` and `final tokenStorageProvider = Provider<TokenStorage>(...)`. Later tasks read the token exclusively through this provider.

- [ ] **Step 1: Write the failing test**

Create `mobile/test/core/storage/token_storage_test.dart`:

```dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockFlutterSecureStorage mockStorage;
  late TokenStorage tokenStorage;

  setUp(() {
    mockStorage = MockFlutterSecureStorage();
    tokenStorage = TokenStorage(mockStorage);
  });

  test('writeToken writes to secure storage under the auth_token key', () async {
    when(() => mockStorage.write(key: any(named: 'key'), value: any(named: 'value')))
        .thenAnswer((_) async {});

    await tokenStorage.writeToken('abc123');

    verify(() => mockStorage.write(key: 'auth_token', value: 'abc123')).called(1);
  });

  test('readToken returns the stored value', () async {
    when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer((_) async => 'abc123');

    final result = await tokenStorage.readToken();

    expect(result, 'abc123');
  });

  test('readToken returns null when nothing is stored', () async {
    when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer((_) async => null);

    final result = await tokenStorage.readToken();

    expect(result, isNull);
  });

  test('clearToken deletes the stored value', () async {
    when(() => mockStorage.delete(key: any(named: 'key'))).thenAnswer((_) async {});

    await tokenStorage.clearToken();

    verify(() => mockStorage.delete(key: 'auth_token')).called(1);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd mobile && flutter test test/core/storage/token_storage_test.dart
```

Expected: FAIL — `token_storage.dart` doesn't exist yet (compile/analysis error, `TokenStorage` undefined).

- [ ] **Step 3: Implement the token storage wrapper**

Create `mobile/lib/core/storage/token_storage.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  TokenStorage(this._storage);

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> writeToken(String token) => _storage.write(key: _tokenKey, value: token);

  Future<void> clearToken() => _storage.delete(key: _tokenKey);
}

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage(const FlutterSecureStorage());
});
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd mobile && flutter test test/core/storage/token_storage_test.dart
```

Expected: PASS — 4 tests.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/core/storage/token_storage.dart mobile/test/core/storage/token_storage_test.dart
git commit -m "feat(mobile): add secure token storage wrapper"
```

---

### Task 3: Auth session state

**Files:**
- Create: `mobile/lib/features/auth/auth_state.dart`
- Test: `mobile/test/features/auth/auth_state_test.dart`

**Interfaces:**
- Consumes: `tokenStorageProvider` from Task 2 (`TokenStorage.readToken()`, `TokenStorage.clearToken()`).
- Produces: `class AuthState { final bool isChecking; final String? token; bool get isLoggedIn; static const initial; }`, `class AuthNotifier extends Notifier<AuthState> { Future<void> checkStoredSession(); Future<void> signOut(); }`, `final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new)`. Tasks 4 and 6 read `authNotifierProvider` for the current token and call `signOut()`/`checkStoredSession()`.

- [ ] **Step 1: Write the failing test**

Create `mobile/test/features/auth/auth_state_test.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_state.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  late MockTokenStorage mockTokenStorage;
  late ProviderContainer container;

  setUp(() {
    mockTokenStorage = MockTokenStorage();
    container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(mockTokenStorage)],
    );
  });

  tearDown(() => container.dispose());

  test('initial state is checking, with no token', () {
    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isTrue);
    expect(state.token, isNull);
    expect(state.isLoggedIn, isFalse);
  });

  test('checkStoredSession loads a stored token and stops checking', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => 'stored-token');

    await container.read(authNotifierProvider.notifier).checkStoredSession();

    final state = container.read(authNotifierProvider);
    expect(state.isChecking, isFalse);
    expect(state.token, 'stored-token');
    expect(state.isLoggedIn, isTrue);
  });

  test('checkStoredSession with no stored token results in signed-out state', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => null);

    await container.read(authNotifierProvider.notifier).checkStoredSession();

    expect(container.read(authNotifierProvider).isLoggedIn, isFalse);
  });

  test('signOut clears the stored token and updates state', () async {
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => 'stored-token');
    when(() => mockTokenStorage.clearToken()).thenAnswer((_) async {});
    await container.read(authNotifierProvider.notifier).checkStoredSession();

    await container.read(authNotifierProvider.notifier).signOut();

    final state = container.read(authNotifierProvider);
    expect(state.isLoggedIn, isFalse);
    expect(state.token, isNull);
    verify(() => mockTokenStorage.clearToken()).called(1);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd mobile && flutter test test/features/auth/auth_state_test.dart
```

Expected: FAIL — `auth_state.dart` doesn't exist yet.

- [ ] **Step 3: Implement the auth state notifier**

Create `mobile/lib/features/auth/auth_state.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/storage/token_storage.dart';

class AuthState {
  const AuthState({required this.isChecking, this.token});

  final bool isChecking;
  final String? token;

  bool get isLoggedIn => !isChecking && token != null;

  static const initial = AuthState(isChecking: true);
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => AuthState.initial;

  Future<void> checkStoredSession() async {
    final storage = ref.read(tokenStorageProvider);
    final token = await storage.readToken();
    state = AuthState(isChecking: false, token: token);
  }

  Future<void> signOut() async {
    final storage = ref.read(tokenStorageProvider);
    await storage.clearToken();
    state = const AuthState(isChecking: false, token: null);
  }
}

final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd mobile && flutter test test/features/auth/auth_state_test.dart
```

Expected: PASS — 4 tests.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/features/auth/auth_state.dart mobile/test/features/auth/auth_state_test.dart
git commit -m "feat(mobile): add auth session state notifier"
```

---

### Task 4: Dio API client + auth interceptor

**Files:**
- Create: `mobile/lib/core/api/auth_interceptor.dart`
- Create: `mobile/lib/core/api/api_client.dart`
- Test: `mobile/test/core/api/auth_interceptor_test.dart`

**Interfaces:**
- Consumes: `authNotifierProvider` from Task 3 (`.token`, `.notifier.signOut()`).
- Produces: `class AuthInterceptor extends Interceptor { AuthInterceptor(Ref ref); }`, `final apiClientProvider = Provider<Dio>(...)`. Task 6's `healthCheckProvider` reads `apiClientProvider`.

- [ ] **Step 1: Write the failing test**

Create `mobile/test/core/api/auth_interceptor_test.dart`:

```dart
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/api/auth_interceptor.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/auth_state.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

final _refProvider = Provider<Ref>((ref) => ref);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.statusCode);
  final int statusCode;
  RequestOptions? capturedOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    capturedOptions = options;
    return ResponseBody.fromString(
      '{}',
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('attaches Authorization header when a token is present', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'seeded-token')),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(200);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await dio.get<void>('/ping');

    expect(adapter.capturedOptions?.headers['Authorization'], 'Bearer seeded-token');
  });

  test('omits Authorization header when no token is present', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(200);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await dio.get<void>('/ping');

    expect(adapter.capturedOptions?.headers.containsKey('Authorization'), isFalse);
  });

  test('signs out when a request comes back 401', () async {
    final mockTokenStorage = MockTokenStorage();
    when(() => mockTokenStorage.clearToken()).thenAnswer((_) async {});
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(mockTokenStorage),
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'expired-token')),
        ),
      ],
    );
    addTearDown(container.dispose);

    final adapter = _FakeHttpClientAdapter(401);
    final dio = Dio(BaseOptions(baseUrl: 'http://example.com'))
      ..httpClientAdapter = adapter
      ..interceptors.add(AuthInterceptor(container.read(_refProvider)));

    await expectLater(dio.get<void>('/protected'), throwsA(isA<DioException>()));
    await Future<void>.delayed(Duration.zero);

    expect(container.read(authNotifierProvider).isLoggedIn, isFalse);
    verify(() => mockTokenStorage.clearToken()).called(1);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd mobile && flutter test test/core/api/auth_interceptor_test.dart
```

Expected: FAIL — `auth_interceptor.dart` doesn't exist yet.

- [ ] **Step 3: Implement the auth interceptor**

Create `mobile/lib/core/api/auth_interceptor.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/features/auth/auth_state.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this.ref);

  final Ref ref;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = ref.read(authNotifierProvider).token;
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      ref.read(authNotifierProvider.notifier).signOut();
    }
    handler.next(err);
  }
}
```

- [ ] **Step 4: Implement the API client**

Create `mobile/lib/core/api/api_client.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/auth_interceptor.dart';

// Android emulator's alias for the host machine's localhost. iOS simulator
// and physical devices need a different value passed via --dart-define.
const _defaultBaseUrl = 'http://10.0.2.2:3000/api';

final apiClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: const String.fromEnvironment('API_BASE_URL', defaultValue: _defaultBaseUrl),
    ),
  );
  dio.interceptors.add(AuthInterceptor(ref));
  return dio;
});
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
cd mobile && flutter test test/core/api/auth_interceptor_test.dart
```

Expected: PASS — 3 tests.

- [ ] **Step 6: Run the full suite to check for regressions**

```bash
cd mobile && flutter test
```

Expected: PASS — 11 tests total (4 + 4 + 3 from Tasks 2-4, plus the untouched stock counter test).

- [ ] **Step 7: Commit**

```bash
git add mobile/lib/core/api/ mobile/test/core/api/
git commit -m "feat(mobile): add dio API client with auth interceptor"
```

---

### Task 5: Theme

**Files:**
- Create: `mobile/lib/core/theme/app_colors.dart`
- Create: `mobile/lib/core/theme/app_theme.dart`
- Test: `mobile/test/core/theme/app_theme_test.dart`

**Interfaces:**
- Consumes: nothing (pure constants).
- Produces: `class AppColors { ... }`, `class AppSpacing { static const xs, sm, md, lg, xl; }`, `class AppTheme { static ThemeData get light; static ThemeData get dark; }`. Task 7's `main.dart` uses `AppTheme.light`/`AppTheme.dark`.

Palette values below were read directly from `Design/ServLocal App (standalone).html`'s embedded stylesheet: the declared `--teal`/`--teal-d`/`--green` custom properties, plus the most frequently recurring semantic colors (error red, warning amber, info purple, ink text, muted grays, light/dark surfaces and borders).

- [ ] **Step 1: Write the failing test**

Create `mobile/test/core/theme/app_theme_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';

void main() {
  testWidgets('light and dark themes build without throwing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const SizedBox(),
      ),
    );

    expect(find.byType(SizedBox), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd mobile && flutter test test/core/theme/app_theme_test.dart
```

Expected: FAIL — `app_theme.dart` doesn't exist yet.

- [ ] **Step 3: Implement the color palette**

Create `mobile/lib/core/theme/app_colors.dart`:

```dart
import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  // Brand
  static const teal = Color(0xFF0097A7);
  static const tealDark = Color(0xFF00838F);
  static const tealDarkMode = Color(0xFF00C2B8);
  static const green = Color(0xFF22C55E);
  static const greenDark = Color(0xFF15803D);

  // Semantic
  static const error = Color(0xFFEF4444);
  static const errorDark = Color(0xFFDC2626);
  static const warning = Color(0xFFF59E0B);
  static const warningDark = Color(0xFFFBBF24);
  static const info = Color(0xFF7C3AED);

  // Light theme surfaces/text
  static const lightBackground = Color(0xFFF5F7FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE6EAF0);
  static const lightTextPrimary = Color(0xFF1A1A2E);
  static const lightTextSecondary = Color(0xFF6B7280);
  static const lightTextTertiary = Color(0xFF9AA3B2);

  // Dark theme surfaces/text
  static const darkBackground = Color(0xFF0B0B12);
  static const darkSurface = Color(0xFF1A1A2E);
  static const darkBorder = Color(0xFF3A4254);
  static const darkTextPrimary = Color(0xFFF5F7FA);
  static const darkTextSecondary = Color(0xFF9AA3B2);
}
```

- [ ] **Step 4: Implement the theme**

Create `mobile/lib/core/theme/app_theme.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? AppColors.tealDarkMode : AppColors.teal,
      onPrimary: Colors.white,
      secondary: isDark ? AppColors.greenDark : AppColors.green,
      onSecondary: Colors.white,
      error: isDark ? AppColors.errorDark : AppColors.error,
      onError: Colors.white,
      surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      onSurface: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      dividerColor: isDark ? AppColors.darkBorder : AppColors.lightBorder,
    );
  }
}
```

- [ ] **Step 5: Run the test to verify it passes**

```bash
cd mobile && flutter test test/core/theme/app_theme_test.dart
```

Expected: PASS — 1 test.

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/core/theme/ mobile/test/core/theme/
git commit -m "feat(mobile): add app theme with palette extracted from the prototype"
```

---

### Task 6: Placeholder screens, splash screen, and router

**Files:**
- Create: `mobile/lib/features/home_placeholder/home_placeholder_screen.dart`
- Create: `mobile/lib/features/signed_out_placeholder/signed_out_placeholder_screen.dart`
- Create: `mobile/lib/features/splash/splash_screen.dart`
- Create: `mobile/lib/core/router/app_router.dart`
- Test: `mobile/test/core/router/app_router_test.dart`

**Interfaces:**
- Consumes: `authNotifierProvider` (Task 3), `apiClientProvider` (Task 4).
- Produces: `class HomePlaceholderScreen extends StatelessWidget`, `class SignedOutPlaceholderScreen extends StatelessWidget`, `class SplashScreen extends ConsumerStatefulWidget`, `final healthCheckProvider = FutureProvider<bool>(...)`, `final appRouterProvider = Provider<GoRouter>(...)`. Task 7's `main.dart` uses `appRouterProvider`; Task 7's smoke test overrides `healthCheckProvider`.

- [ ] **Step 1: Create the placeholder screens**

Create `mobile/lib/features/home_placeholder/home_placeholder_screen.dart`:

```dart
import 'package:flutter/material.dart';

class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Home (placeholder)')),
    );
  }
}
```

Create `mobile/lib/features/signed_out_placeholder/signed_out_placeholder_screen.dart`:

```dart
import 'package:flutter/material.dart';

class SignedOutPlaceholderScreen extends StatelessWidget {
  const SignedOutPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Signed out (placeholder)')),
    );
  }
}
```

These two have no dedicated test file — Task 6 Step 5's router test asserts their text renders, which is the coverage that matters (they hold no logic of their own).

- [ ] **Step 2: Create the splash screen**

Create `mobile/lib/features/splash/splash_screen.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/features/auth/auth_state.dart';

final healthCheckProvider = FutureProvider<bool>((ref) async {
  final dio = ref.watch(apiClientProvider);
  final healthUri = Uri.parse(dio.options.baseUrl).replace(path: '/health');
  try {
    final response = await dio.get<void>(healthUri.toString());
    return response.statusCode == 200;
  } on DioException {
    return false;
  }
});

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authNotifierProvider.notifier).checkStoredSession());
  }

  @override
  Widget build(BuildContext context) {
    final health = ref.watch(healthCheckProvider);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            health.when(
              data: (isHealthy) => Text(isHealthy ? 'Connected' : 'Connection failed'),
              loading: () => const Text('Checking connection...'),
              error: (_, __) => const Text('Connection failed'),
            ),
          ],
        ),
      ),
    );
  }
}
```

Note: `apiClientProvider`'s base URL already ends in `/api` (see Task 4); `GET /health` is intentionally unprefixed on the backend (documented in the project's `CLAUDE.md`), so this resolves the health-check URL against the host/port only, stripping the `/api` path.

- [ ] **Step 3: Write the failing router test**

Create `mobile/test/core/router/app_router_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/features/auth/auth_state.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(this._initial);
  final AuthState _initial;
  @override
  AuthState build() => _initial;
}

void main() {
  testWidgets('redirects to the signed-out placeholder when there is no stored token', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: null)),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Signed out (placeholder)'), findsOneWidget);
  });

  testWidgets('redirects to the home placeholder when a token is stored', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authNotifierProvider.overrideWith(
          () => _FakeAuthNotifier(const AuthState(isChecking: false, token: 'stored-token')),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(appRouterProvider)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home (placeholder)'), findsOneWidget);
  });
}
```

Both fake states set `isChecking: false` from the start, so `redirect` sends navigation straight to `/home` or `/signed-out` without ever building `SplashScreen` — no network/storage mocking needed for this test.

- [ ] **Step 4: Run the test to verify it fails**

```bash
cd mobile && flutter test test/core/router/app_router_test.dart
```

Expected: FAIL — `app_router.dart` doesn't exist yet.

- [ ] **Step 5: Implement the router**

Create `mobile/lib/core/router/app_router.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/features/home_placeholder/home_placeholder_screen.dart';
import 'package:mobile/features/signed_out_placeholder/signed_out_placeholder_screen.dart';
import 'package:mobile/features/splash/splash_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authNotifierProvider, (_, __) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/home', builder: (context, state) => const HomePlaceholderScreen()),
      GoRoute(path: '/signed-out', builder: (context, state) => const SignedOutPlaceholderScreen()),
    ],
    redirect: (context, state) {
      final authState = ref.read(authNotifierProvider);
      final location = state.matchedLocation;

      if (authState.isChecking) {
        return location == '/splash' ? null : '/splash';
      }
      if (authState.isLoggedIn) {
        return location == '/home' ? null : '/home';
      }
      return location == '/signed-out' ? null : '/signed-out';
    },
  );
});
```

- [ ] **Step 6: Run the test to verify it passes**

```bash
cd mobile && flutter test test/core/router/app_router_test.dart
```

Expected: PASS — 2 tests.

- [ ] **Step 7: Run the full suite to check for regressions**

```bash
cd mobile && flutter test
```

Expected: PASS — 14 tests total (all of Tasks 2-6, plus the untouched stock counter test).

- [ ] **Step 8: Commit**

```bash
git add mobile/lib/features/home_placeholder/ mobile/lib/features/signed_out_placeholder/ mobile/lib/features/splash/ mobile/lib/core/router/ mobile/test/core/router/
git commit -m "feat(mobile): add splash screen, placeholders, and auth-gated router"
```

---

### Task 7: Wire main.dart and verify end-to-end

**Files:**
- Modify: `mobile/lib/main.dart`
- Modify: `mobile/test/widget_test.dart` (replace the stock counter test)

**Interfaces:**
- Consumes: `appRouterProvider` (Task 6), `AppTheme` (Task 5).
- Produces: `class ServLocalApp extends ConsumerWidget` — the app's root widget, run via `main()`.

- [ ] **Step 1: Replace the stock counter test with the real smoke test**

Overwrite `mobile/test/widget_test.dart`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/splash/splash_screen.dart';
import 'package:mobile/main.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  testWidgets('app boots and renders the splash screen', (tester) async {
    final mockTokenStorage = MockTokenStorage();
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => null);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(mockTokenStorage),
          healthCheckProvider.overrideWith((ref) async => false),
        ],
        child: const ServLocalApp(),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
  });
}
```

Overriding `tokenStorageProvider` and `healthCheckProvider` keeps this test deterministic and offline — it never touches the real secure-storage platform channel or a real network call.

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd mobile && flutter test test/widget_test.dart
```

Expected: FAIL — `main.dart` doesn't export `ServLocalApp` yet (still the stock counter app).

- [ ] **Step 3: Replace main.dart**

Overwrite `mobile/lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile/core/router/app_router.dart';
import 'package:mobile/core/theme/app_theme.dart';

void main() {
  runApp(const ProviderScope(child: ServLocalApp()));
}

class ServLocalApp extends ConsumerWidget {
  const ServLocalApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'ServLocal',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd mobile && flutter test test/widget_test.dart
```

Expected: PASS — 1 test.

- [ ] **Step 5: Run the full suite**

```bash
cd mobile && flutter test
```

Expected: PASS — 15 tests total, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add mobile/lib/main.dart mobile/test/widget_test.dart
git commit -m "feat(mobile): wire app entry point to router and theme"
```

- [ ] **Step 7: Manual end-to-end verification against the real backend**

This step is not automated — it's the Foundation spec's definition of done and needs a running emulator/simulator.

1. Start the backend: `cd backend && npm run dev` (needs a configured `backend/.env` per the root `CLAUDE.md`).
2. Start an Android emulator or iOS simulator.
3. Run the app pointed at the local backend:
   - Android emulator: `cd mobile && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api`
   - iOS simulator: `cd mobile && flutter run --dart-define=API_BASE_URL=http://localhost:3000/api`
4. Expected: the app launches, briefly shows a spinner with "Checking connection...", then "Connected" (proving dio + the base URL + the real network call all work), then lands on the "Home (placeholder)" or "Signed out (placeholder)" screen (there's no stored token yet, so it should be "Signed out (placeholder)").
5. Troubleshooting: if the Android build fails to reach the backend with a permission-denied-style error, confirm `mobile/android/app/src/main/AndroidManifest.xml` has `<uses-permission android:name="android.permission.INTERNET" />` — `flutter create` includes this by default, so this should not be needed, but is worth checking first if step 4 shows "Connection failed" with the backend confirmed running.

---

## Definition of Done

- [ ] All 7 tasks committed.
- [ ] `cd mobile && flutter test` passes with 0 failures (15 tests).
- [ ] Manual verification (Task 7, Step 7) confirms "Connected" appears when running against the real local backend.
- [ ] `mobile/` folder structure matches the spec's layout, ready for the next sub-project (Auth flow) to add real screens under `features/auth/` without restructuring.
