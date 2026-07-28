# Complete-Profile Step for New Social Sign-Ins Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After a Google sign-in creates a brand-new account (or reaches any account with no phone on file), route the user through a mandatory phone-verification + profile-completion flow that reuses the existing email-signup screens, instead of dropping them straight onto the dashboard with a hollow profile.

**Architecture:** Detect "incomplete" via `session.user?.phone.isEmpty` (no new backend flag). A new `ConfirmPhoneScreen` collects the phone number, then hands off into the *existing* `VerifyPhoneScreen` → `PreferencesScreen` (client) / `WorkerRegistrationScreen` step 3 + `WorkerPlanScreen` (worker) — the same screens the email flow already uses — gated by one new `SignupController.isCompletingSocialProfile` flag so those screens attach to the existing account instead of trying to create a new one.

**Tech Stack:** Flutter (Provider state management, `Navigator` named routes), Node.js/Express/TypeScript backend, Prisma/PostgreSQL, Firebase Admin SDK (phone token verification), Zod validation, Jest/Supertest.

## Global Constraints

- Design source of truth: `docs/superpowers/specs/2026-07-28-social-signin-complete-profile-design.md`. Every task below implements a section of it.
- This is a **mandatory** step (no skip option) — matches how the existing email signup flow already behaves.
- Client completion includes the full existing preferences UI (categories + location + avatar), not a trimmed-down version.
- Apple Sign-In (`AuthService.socialSignIn`) is untouched — still the pre-existing mock stub.
- `flutter analyze` must not exceed the current 2-issue baseline (both pre-existing, in `client_account_screens.dart`, unrelated to this work).
- Backend tests run against the real Neon Postgres database (no Prisma mocking) — only `verifyFirebaseIdToken` (Firebase Admin) gets `jest.spyOn`-mocked, matching the existing pattern in `backend/tests/firebase_endpoint.test.ts`.
- `mobile/` has no mocking library (no mockito/mocktail in `pubspec.yaml`) — do not add one. Match the existing lightweight test style (plain `flutter_test`, real objects, no fakes for `ApiClient`/Firebase).
- The pre-existing `+92`-prefix-vs-US-E.164-display inconsistency in phone fields (`ApiClient.formatE164` defaults to `+92`) is explicitly out of scope — do not touch it.

---

### Task 1: Backend — verified phone attach on `PATCH /api/users/me`

**Files:**
- Modify: `backend/src/controllers/users.controller.ts:1-2` (add import), `:66-112` (`updateCurrentUserSchema` + `updateCurrentUser`)
- Test: `backend/tests/users.test.ts` (append a new `describe` block)

**Interfaces:**
- Consumes: `verifyFirebaseIdToken(idToken: string): Promise<{ uid: string; phone_number?: string }>` from `../lib/firebase` (already exists, already used by `verifyFirebaseTokenHandler` in `auth.controller.ts`).
- Produces: `PATCH /api/users/me` accepts an additional optional body field `firebaseIdToken: string`. When present alongside `phone` and the decoded token's `phone_number` matches, the JSON response's `phoneVerified` is `true` and the Prisma row is updated with `phoneVerified: true`. Existing callers that omit `firebaseIdToken` are unaffected — same response shape as today.

- [ ] **Step 1: Write the failing tests**

Append to `backend/tests/users.test.ts` (add the import at the top alongside the existing ones, and this new `describe` block at the end of the file):

```ts
import * as firebaseLib from '../src/lib/firebase';
```

```ts
describe('PATCH /api/users/me with firebaseIdToken', () => {
  const email = 'social-phone-test@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function createUserAndToken(): Promise<string> {
    const res = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Social Phone Test',
      phone: '+15555550088',
    });
    return res.body.token;
  }

  it('sets phoneVerified to true when the firebaseIdToken matches the submitted phone', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-456',
      phone_number: '+15555550099',
    });

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'valid-token' });

    expect(response.status).toBe(200);
    expect(response.body.phone).toBe('+15555550099');
    expect(response.body.phoneVerified).toBe(true);
  });

  it('rejects when the decoded phone_number does not match the submitted phone, and writes nothing', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-456',
      phone_number: '+19999999999',
    });

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'valid-token' });

    expect(response.status).toBe(401);

    const check = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(check.body.phone).toBe('+15555550088');
    expect(check.body.phoneVerified).toBe(false);
  });

  it('rejects an invalid/expired firebaseIdToken and writes nothing', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockRejectedValueOnce(new Error('Invalid token'));

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'bad-token' });

    expect(response.status).toBe(401);
  });

  it('updates phone without verification when firebaseIdToken is omitted (existing behavior unchanged)', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550077' });

    expect(response.status).toBe(200);
    expect(response.body.phone).toBe('+15555550077');
    expect(response.body.phoneVerified).toBe(false);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run (from `backend/`): `npx jest tests/users.test.ts -t "firebaseIdToken"`
Expected: FAIL — `firebaseIdToken` is not yet in `updateCurrentUserSchema`, so it's silently stripped by Zod and the mocked `verifyFirebaseIdToken` is never called; the first test fails because `phoneVerified` comes back `false` instead of `true`.

- [ ] **Step 3: Implement**

In `backend/src/controllers/users.controller.ts`, add the import at the top of the file (alongside the existing ones):

```ts
import { verifyFirebaseIdToken } from '../lib/firebase';
```

Replace the existing `updateCurrentUserSchema` and `updateCurrentUser`:

```ts
const updateCurrentUserSchema = z.object({
  fullName: z.string().min(2).optional(),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/).optional(),
  location: z.string().trim().max(200).optional(),
  firebaseIdToken: z.string().optional(),
});

export async function updateCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = updateCurrentUserSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { firebaseIdToken, ...rest } = parseResult.data;
  const data: { fullName?: string; phone?: string; location?: string; phoneVerified?: boolean } = { ...rest };

  if (firebaseIdToken) {
    if (!data.phone) {
      res.status(400).json({ error: 'phone is required when firebaseIdToken is provided' });
      return;
    }
    try {
      const decoded = await verifyFirebaseIdToken(firebaseIdToken);
      if (decoded.phone_number !== data.phone) {
        res.status(401).json({ error: 'Phone number does not match the verified Firebase token' });
        return;
      }
      data.phoneVerified = true;
    } catch (error) {
      res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
      return;
    }
  }

  const client = await prisma.client.findUnique({ where: { id: userId } });
  let updatedAccount;
  let userRole = 'CLIENT';

  if (client) {
    updatedAccount = await prisma.client.update({
      where: { id: userId },
      data,
    });
  } else {
    userRole = 'WORKER';
    updatedAccount = await prisma.worker.update({
      where: { id: userId },
      data,
    });
  }

  res.status(200).json({
    id: updatedAccount.id,
    email: updatedAccount.email,
    fullName: updatedAccount.fullName,
    phone: updatedAccount.phone,
    phoneVerified: updatedAccount.phoneVerified,
    location: updatedAccount.location,
    role: userRole,
    avatarUrl: updatedAccount.avatarUrl,
  });
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `npx jest tests/users.test.ts`
Expected: PASS (all tests in the file, including the pre-existing `PATCH /api/users/me` describe block — confirms no regression).

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/users.controller.ts backend/tests/users.test.ts
git commit -m "feat(backend): verify and attach phone via firebaseIdToken on PATCH /users/me"
```

---

### Task 2: Mobile — completion-mode flag + phone-attach service method

**Files:**
- Modify: `mobile/lib/state/app_state.dart:174-186` (`SignupController`)
- Modify: `mobile/lib/services/auth_service.dart` (add method after `updateLocation`, around line 170)
- Test: `mobile/test/state/session_state_test.dart` (append)

**Interfaces:**
- Consumes: `ApiClient.patch(String path, Map<String, dynamic> body): Future<dynamic>` (existing, throws `ApiException` on non-2xx via `_handleResponse`).
- Produces:
  - `SignupController.isCompletingSocialProfile: bool` (default `false`) — read by Tasks 4-7.
  - `AuthService.attachVerifiedPhone({required String phone, String? firebaseIdToken}): Future<void>` — read by Task 5.

- [ ] **Step 1: Write the failing test**

Append to `mobile/test/state/session_state_test.dart` (inside `main()`, after the existing `test(...)`):

```dart
  test('SignupController defaults isCompletingSocialProfile to false and can be toggled', () {
    final signup = SignupController();
    expect(signup.isCompletingSocialProfile, isFalse);
    signup.isCompletingSocialProfile = true;
    expect(signup.isCompletingSocialProfile, isTrue);
  });
```

- [ ] **Step 2: Run test to verify it fails**

Run (from `mobile/`): `flutter test test/state/session_state_test.dart`
Expected: FAIL with "The getter 'isCompletingSocialProfile' isn't defined for the class 'SignupController'".

- [ ] **Step 3: Implement**

In `mobile/lib/state/app_state.dart`, replace the `SignupController` class:

```dart
class SignupController extends ChangeNotifier {
  final AuthService _auth = AuthService();
  final SignupDraft draft = SignupDraft();
  bool isCompletingSocialProfile = false;

  void toggleCategory(String label) {
    draft.categories.contains(label) ? draft.categories.remove(label) : draft.categories.add(label);
    notifyListeners();
  }

  bool hasCategory(String label) => draft.categories.contains(label);

  Future<AppUser> submit(UserRole role) => _auth.register(draft, role);
}
```

In `mobile/lib/services/auth_service.dart`, add this method directly after `updateLocation`:

```dart
  Future<void> attachVerifiedPhone({required String phone, String? firebaseIdToken}) async {
    await _api.patch('/users/me', {
      'phone': phone,
      if (firebaseIdToken != null) 'firebaseIdToken': firebaseIdToken,
    });
  }
```

Note: unlike `updateLocation`, this method does **not** swallow errors in a try/catch — Task 5 relies on `ApiException` propagating so a failed/mismatched phone attach blocks progression with a visible error, per the design spec's error-handling section.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/state/session_state_test.dart`
Expected: PASS.

Also run: `flutter analyze lib/state/app_state.dart lib/services/auth_service.dart`
Expected: "No issues found!"

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/state/app_state.dart mobile/lib/services/auth_service.dart mobile/test/state/session_state_test.dart
git commit -m "feat(mobile): add social-profile-completion flag and phone-attach service call"
```

---

### Task 3: Mobile — new `ConfirmPhoneScreen` + route wiring

**Files:**
- Create: `mobile/lib/screens/auth/confirm_phone_screen.dart`
- Modify: `mobile/lib/routes.dart:8` (add route constant)
- Modify: `mobile/lib/app_routes.dart:69` (register route)
- Test: `mobile/test/screens/auth/confirm_phone_screen_test.dart`

**Interfaces:**
- Consumes: `SignupController.draft.phone: String`, `SignupController.isCompletingSocialProfile: bool` (Task 2), `Routes.verifyPhone` (existing).
- Produces: `Routes.confirmPhone = '/confirm-phone'`; `ConfirmPhoneScreen` widget, read by Task 4's navigation target.

- [ ] **Step 1: Write the failing test**

Create `mobile/test/screens/auth/confirm_phone_screen_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/routes.dart';
import 'package:servlocal/screens/auth/confirm_phone_screen.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  testWidgets('rejects an invalid phone number', (tester) async {
    final signup = SignupController();
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(value: signup, child: const ConfirmPhoneScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '123');
    await tester.tap(find.text('Continue'));
    await tester.pump();

    expect(find.text('Enter a valid phone number'), findsOneWidget);
    expect(signup.isCompletingSocialProfile, isFalse);
  });

  testWidgets('submitting a valid phone stores it and marks completingSocialProfile', (tester) async {
    final signup = SignupController();
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          Routes.verifyPhone: (_) => const Scaffold(body: Text('Verify Phone Placeholder')),
        },
        home: ChangeNotifierProvider.value(value: signup, child: const ConfirmPhoneScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '5551234567');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(signup.draft.phone, equals('5551234567'));
    expect(signup.isCompletingSocialProfile, isTrue);
    expect(find.text('Verify Phone Placeholder'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run (from `mobile/`): `flutter test test/screens/auth/confirm_phone_screen_test.dart`
Expected: FAIL — `package:servlocal/screens/auth/confirm_phone_screen.dart` doesn't exist yet, and `Routes.confirmPhone` isn't referenced yet either (compile error).

- [ ] **Step 3: Implement**

In `mobile/lib/routes.dart`, add this line right after `static const verifyPhone = '/verify-phone';`:

```dart
  static const confirmPhone = '/confirm-phone';
```

Create `mobile/lib/screens/auth/confirm_phone_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Shown right after a new social sign-in when the account has no phone on
/// file yet. Collects the number, then hands off into the same
/// VerifyPhoneScreen the email signup flow already uses.
class ConfirmPhoneScreen extends StatefulWidget {
  const ConfirmPhoneScreen({super.key});

  @override
  State<ConfirmPhoneScreen> createState() => _ConfirmPhoneScreenState();
}

class _ConfirmPhoneScreenState extends State<ConfirmPhoneScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final signup = context.read<SignupController>();
    signup.draft.phone = _phone.text.trim();
    signup.isCompletingSocialProfile = true;
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.verifyPhone);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            const SLHeader(
              title: "What's your number?",
              subtitle: "We'll text you a code to verify it",
              radius: 28,
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                  children: [
                    const SLFieldLabel('Phone Number'),
                    SLTextField(
                      controller: _phone,
                      icon: Icons.phone_iphone_rounded,
                      hint: '300 1234567',
                      prefixText: '+92  ',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      validator: Validators.phone,
                      onSubmitted: (_) => _continue(),
                    ),
                    const SizedBox(height: 22),
                    SLPrimaryButton('Continue', onTap: _continue),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

In `mobile/lib/app_routes.dart`, add this line right after `Routes.verifyPhone: (_) => const VerifyPhoneScreen(),`:

```dart
  Routes.confirmPhone: (_) => const ConfirmPhoneScreen(),
```

Add the corresponding import near the other auth screen imports in `mobile/lib/app_routes.dart`:

```dart
import 'screens/auth/confirm_phone_screen.dart';
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/screens/auth/confirm_phone_screen_test.dart`
Expected: PASS.

Also run: `flutter analyze`
Expected: issue count unchanged from baseline (2).

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/routes.dart mobile/lib/app_routes.dart mobile/lib/screens/auth/confirm_phone_screen.dart mobile/test/screens/auth/confirm_phone_screen_test.dart
git commit -m "feat(mobile): add ConfirmPhoneScreen for social-signin profile completion"
```

---

### Task 4: Mobile — trigger the flow from `SignInScreen`, and reset it at the normal-signup entry points

**Files:**
- Modify: `mobile/lib/screens/auth/sign_in_screen.dart:52-66` (`_socialSignIn`)
- Modify: `mobile/lib/screens/auth/create_account_screen.dart:40-41` (`_continue`)
- Modify: `mobile/lib/screens/worker/worker_registration_screen.dart:72-73` (`_continueStep1`)

**Interfaces:**
- Consumes: `SessionState.user: AppUser?`, `AppUser.phone: String` (existing), `Routes.confirmPhone` (Task 3), `SignupController.isCompletingSocialProfile` (Task 2).
- Produces: none consumed by later tasks — these are the two entry points (social vs. normal signup), covered together since they're two sides of the same flag.

Per the design spec's Mode Flag section, `isCompletingSocialProfile` must also reset to `false` whenever a *normal* signup flow starts, so it can't leak into a later, unrelated signup attempt in the same app session (e.g. someone abandons the social completion flow, signs out, then starts a fresh email signup).

- [ ] **Step 1: Write the failing test**

This method's behavior is exercised end-to-end via a real Google sign-in, which cannot be driven by an automated test (no way to simulate the Google OAuth popup in `flutter test`) — consistent with how `signInWithGoogle()` itself has no widget test today. Skip to manual verification, tracked in Task 8.

- [ ] **Step 2: N/A** (see Step 1)

- [ ] **Step 3: Implement**

In `mobile/lib/screens/auth/create_account_screen.dart`, add one line at the very start of `_continue()` (right after `if (!_formKey.currentState!.validate()) return;`):

```dart
    context.read<SignupController>().isCompletingSocialProfile = false;
```

In `mobile/lib/screens/worker/worker_registration_screen.dart`, add one line at the very start of `_continueStep1()` (right after `if (!_step1FormKey.currentState!.validate()) return;`):

```dart
    context.read<SignupController>().isCompletingSocialProfile = false;
```

In `mobile/lib/screens/auth/sign_in_screen.dart`, replace `_socialSignIn`:

```dart
  Future<void> _socialSignIn(String provider) async {
    final session = context.read<SessionState>();
    try {
      await session.signInWithSocial(provider);
    } catch (_) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || !session.isSignedIn) return;
    if (session.user?.phone.trim().isEmpty ?? true) {
      Navigator.pushNamed(context, Routes.confirmPhone);
      return;
    }
    Navigator.pushNamedAndRemoveUntil(
      context,
      session.isPro ? Routes.workerDashboard : Routes.home,
      (route) => false,
    );
  }
```

- [ ] **Step 4: Verify**

Run: `flutter analyze lib/screens/auth/sign_in_screen.dart lib/screens/auth/create_account_screen.dart lib/screens/worker/worker_registration_screen.dart`
Expected: "No issues found!"

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/auth/sign_in_screen.dart mobile/lib/screens/auth/create_account_screen.dart mobile/lib/screens/worker/worker_registration_screen.dart
git commit -m "feat(mobile): route incomplete social sign-ins into the confirm-phone flow, reset the flag on normal signup"
```

---

### Task 5: Mobile — `VerifyPhoneScreen` completion-mode branch

**Files:**
- Modify: `mobile/lib/screens/auth/verify_phone_screen.dart:102-147` (`_verify`)

**Interfaces:**
- Consumes: `SignupController.isCompletingSocialProfile` (Task 2), `AuthService.attachVerifiedPhone` (Task 2), `ApiClient.formatE164` (existing), `ApiException` (existing, from `api_client.dart`, already imported in this file).
- Produces: none consumed by later tasks.

- [ ] **Step 1: Write the failing test**

This screen depends on `FirebaseAuth.instance.verifyPhoneNumber` inside `initState`, which needs a real Firebase project connection — there is no existing widget test for this file (confirmed: no test references `VerifyPhoneScreen` anywhere in `mobile/test/`), and this codebase does not currently mock Firebase plugins for widget tests. Skip to manual verification, tracked in Task 8, consistent with how this file's Firebase dependency is already handled.

- [ ] **Step 2: N/A** (see Step 1)

- [ ] **Step 3: Implement**

In `mobile/lib/screens/auth/verify_phone_screen.dart`, replace `_verify`:

```dart
  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    final isPro = session.isPro;
    setState(() => _busy = true);
    final phone = signup.draft.phone;
    try {
      if (signup.isCompletingSocialProfile) {
        final formattedPhone = ApiClient.formatE164(phone);
        if (_verificationId != null && _verificationId!.isNotEmpty) {
          final credential = PhoneAuthProvider.credential(
            verificationId: _verificationId!,
            smsCode: _code.trim(),
          );
          final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
          final idToken = await userCredential.user?.getIdToken();
          await AuthService().attachVerifiedPhone(phone: formattedPhone, firebaseIdToken: idToken);
        } else {
          await AuthService().verifyOtp(phone, _code);
          await AuthService().attachVerifiedPhone(phone: formattedPhone);
        }
      } else if (_verificationId != null && _verificationId!.isNotEmpty) {
        final credential = PhoneAuthProvider.credential(
          verificationId: _verificationId!,
          smsCode: _code.trim(),
        );
        final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
        final idToken = await userCredential.user?.getIdToken();
        if (idToken != null) {
          await AuthService().verifyFirebaseToken(idToken);
        }
        try {
          final user = await signup.submit(isPro ? UserRole.pro : UserRole.client);
          session.adopt(user);
        } catch (e) {
          // Fallback for offline testing or pre-existing user
        }
      } else {
        await AuthService().verifyOtp(phone, _code);
        try {
          final user = await signup.submit(isPro ? UserRole.pro : UserRole.client);
          session.adopt(user);
        } catch (e) {
          // Fallback for offline testing or pre-existing user
        }
      }

      if (!mounted) return;
      setState(() => _busy = false);
      if (isPro) {
        Navigator.pushNamed(context, Routes.workerRegistration, arguments: {'step': 3});
      } else {
        Navigator.pushNamed(context, Routes.preferences);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message ?? 'That code doesn\'t look right', icon: Icons.error_outline);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, 'That code doesn\'t look right', icon: Icons.error_outline);
    }
  }
```

The new `on ApiException catch (e)` clause (placed before the generic `catch (_)`) makes a failed/mismatched phone-attach surface its real backend message (e.g. "Phone number does not match the verified Firebase token") instead of the generic wrong-code message, per the design spec's error-handling section — and it blocks progression exactly like the existing wrong-code path, since `_verify()` only reaches `Navigator.pushNamed` after the `try` block completes without throwing.

- [ ] **Step 4: Verify**

Run: `flutter analyze lib/screens/auth/verify_phone_screen.dart`
Expected: "No issues found!"

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/auth/verify_phone_screen.dart
git commit -m "feat(mobile): attach and verify phone on the existing account in completion mode"
```

---

### Task 6: Mobile — `PreferencesScreen` avatar default + completion-mode finish

**Files:**
- Modify: `mobile/lib/screens/auth/preferences_screen.dart:35-59` (`_finish`), `:63-193` (`build` — avatar picker block only)

**Interfaces:**
- Consumes: `SignupController.isCompletingSocialProfile` (Task 2), `AuthService.fetchCurrentUser()` (existing), `SessionState.user?.avatarUrl` (existing).
- Produces: none consumed by later tasks.

- [ ] **Step 1: Write the failing test**

Same constraint as Task 5: this screen's `_finish()` calls real network methods (`AuthService().uploadAvatar`, `session.updateLocation`, `AuthService().fetchCurrentUser`) with no mocking layer available in `mobile/`, and the avatar-default-to-network-image change needs an `HttpClient` override to test in isolation — CLAUDE.md already documents this exact class of gap elsewhere (`Avatar`'s `imageUrl` fallback path). Skip to manual verification, tracked in Task 8.

- [ ] **Step 2: N/A** (see Step 1)

- [ ] **Step 3: Implement**

In `mobile/lib/screens/auth/preferences_screen.dart`, replace `_finish`:

```dart
  Future<void> _finish() async {
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    setState(() => _busy = true);
    try {
      if (signup.isCompletingSocialProfile) {
        if (signup.draft.avatarBytes != null) {
          await AuthService().uploadAvatar(signup.draft.avatarBytes!);
        }
        if (signup.draft.location.trim().isNotEmpty) {
          await session.updateLocation(signup.draft.location.trim());
        }
        final refreshed = await AuthService().fetchCurrentUser();
        if (!mounted) return;
        if (refreshed != null) session.adopt(refreshed);
        signup.isCompletingSocialProfile = false;
      } else {
        final user = await signup.submit(session.role);
        if (!mounted) return;
        session.adopt(user);
        if (signup.draft.avatarBytes != null) {
          await AuthService().uploadAvatar(signup.draft.avatarBytes!);
        }
        if (signup.draft.location.trim().isNotEmpty) {
          await session.updateLocation(signup.draft.location.trim());
        }
      }
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, Routes.home, (route) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final msg = e is ApiException
          ? e.message
          : e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      slSnack(context, msg, icon: Icons.error_outline);
    }
  }
```

In `build()`, add `session` alongside the existing `signup` watch:

```dart
    final signup = context.watch<SignupController>();
    final session = context.watch<SessionState>();
```

Replace the avatar picker's image-or-placeholder block:

```dart
                                child: signup.draft.avatarBytes != null
                                    ? Image.memory(signup.draft.avatarBytes!, fit: BoxFit.cover)
                                    : (session.user?.avatarUrl != null
                                        ? Image.network(session.user!.avatarUrl!, fit: BoxFit.cover)
                                        : Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Icons.person_add_alt_1_rounded, size: 28, color: SL.teal),
                                              const SizedBox(height: 3),
                                              Text(
                                                'Add photo',
                                                style: SL.manrope(10, weight: FontWeight.w800, color: SL.teal),
                                              ),
                                            ],
                                          )),
```

- [ ] **Step 4: Verify**

Run: `flutter analyze lib/screens/auth/preferences_screen.dart`
Expected: "No issues found!"

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/auth/preferences_screen.dart
git commit -m "feat(mobile): default preferences avatar to the social photo, refresh session on completion"
```

---

### Task 7: Mobile — `WorkerRegistrationScreen` step 3 avatar default + session-refresh fix

**Files:**
- Modify: `mobile/lib/screens/worker/worker_registration_screen.dart:94-140` (`_continueStep3`, plus a new private helper), `:354-439` (`_buildStep3View` — avatar picker block only)

**Interfaces:**
- Consumes: `SignupController.isCompletingSocialProfile` (Task 2), `AuthService.fetchCurrentUser()` (existing), `SessionState.user?.avatarUrl` (existing).
- Produces: none consumed by later tasks.

- [ ] **Step 1: Write the failing test**

Same constraint as Task 6 — real network calls, no mocking layer, and the avatar-default change needs an `HttpClient` override. Skip to manual verification, tracked in Task 8.

- [ ] **Step 2: N/A** (see Step 1)

- [ ] **Step 3: Implement**

In `mobile/lib/screens/worker/worker_registration_screen.dart`, replace `_continueStep3` and add the new helper directly after it:

```dart
  Future<void> _continueStep3() async {
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    final verification = context.read<VerificationController>();

    if (verification.idDoc == null) {
      slSnack(context, 'Please upload a Government-issued ID to continue', icon: Icons.warning_amber_rounded);
      return;
    }

    if (verification.insuranceDoc == null) {
      slSnack(context, 'Please upload Proof of Insurance to continue', icon: Icons.warning_amber_rounded);
      return;
    }

    signup.draft.categories.clear();
    signup.draft.categories.add(_selectedTrade);

    setState(() => _errorMessage = null);

    try {
      if (signup.draft.avatarBytes != null) {
        await AuthService().uploadAvatar(signup.draft.avatarBytes!);
      }
      if (signup.draft.location.trim().isNotEmpty) {
        await session.updateLocation(signup.draft.location.trim());
      }

      await AuthService().createWorkerProfile(
        trade: _selectedTrade,
        serviceArea: '${signup.draft.location} · $_selectedRadius',
      );

      await AuthService().uploadGovId(verification.idDoc!);
      await AuthService().uploadInsuranceDoc(verification.insuranceDoc!);

      await _adoptFinalUser(signup, session);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.pushNamed(context, Routes.workerPlan);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Notice: Worker profile setup complete', icon: Icons.info_outline);
      await _adoptFinalUser(signup, session);
      Navigator.pushNamed(context, Routes.workerPlan);
    }
  }

  Future<void> _adoptFinalUser(SignupController signup, SessionState session) async {
    if (signup.isCompletingSocialProfile) {
      final refreshed = await AuthService().fetchCurrentUser();
      if (refreshed != null) session.adopt(refreshed);
      signup.isCompletingSocialProfile = false;
    } else {
      session.adopt(signup.draft.toUser(UserRole.pro));
    }
  }
```

In `_buildStep3View()`, add `session` alongside the existing watches:

```dart
    final signup = context.watch<SignupController>();
    final verification = context.watch<VerificationController>();
    final session = context.watch<SessionState>();
```

Replace the avatar picker's image-or-placeholder block:

```dart
                        child: signup.draft.avatarBytes != null
                            ? Image.memory(signup.draft.avatarBytes!, fit: BoxFit.cover)
                            : (session.user?.avatarUrl != null
                                ? Image.network(session.user!.avatarUrl!, fit: BoxFit.cover)
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.person_rounded, size: 42, color: SL.teal),
                                    ],
                                  )),
```

- [ ] **Step 4: Verify**

Run: `flutter analyze lib/screens/worker/worker_registration_screen.dart`
Expected: "No issues found!"

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/worker/worker_registration_screen.dart
git commit -m "feat(mobile): default worker step-3 avatar to the social photo, refresh session on completion"
```

---

### Task 8: Manual end-to-end verification

**Files:** none (verification only)

**Interfaces:** none.

- [ ] **Step 1: Run the full automated suites**

```bash
cd backend && npm test
cd mobile && flutter test && flutter analyze
```

Expected: all backend tests pass (including the 4 new ones from Task 1); all mobile tests pass (including the 3 new ones from Tasks 2-3); `flutter analyze` reports exactly 2 issues (the pre-existing baseline).

- [ ] **Step 2: Manual new-client social sign-up**

Start the backend (`npm run dev` in `backend/`) and the mobile app in a real browser (`flutter run -d web-server`, per this session's earlier `mobile-web` launch config). On the sign-in screen, with "I need help" selected, tap "Continue with Google" using a Google account with no existing ServLocal account. Confirm: lands on the new "What's your number?" screen (not the dashboard) → enter a phone number → receive and enter the real SMS code → lands on Preferences, with the avatar already showing the Google account's photo → finish → lands on the dashboard. Then check `GET /api/users/me` (or query the database directly) to confirm `phone`, `phoneVerified: true`, and `location` are all set.

- [ ] **Step 3: Manual new-worker social sign-up**

Repeat Step 2 with "I'm a pro" selected and a different, never-used Google account. Confirm: same confirm-phone/verify-phone screens, then lands on Worker Registration step 3 (avatar/trade/location/docs, avatar defaulting to the Google photo) → upload both documents → continue → lands on the existing Worker Plan (mock Stripe) screen → complete it → lands on the worker dashboard.

- [ ] **Step 4: Manual regression check on the existing email flow**

Sign up a brand-new account via "Create account" (email flow, not Google) end to end, for both a client and a worker. Confirm both complete exactly as they did before this plan (no behavior change — this exercises the `else` branches added in Tasks 5-7 that must remain byte-identical to prior behavior).

- [ ] **Step 5: Regression check on an existing, already-complete Google account**

Sign in again with the SAME Google account used in Step 2 (which now has a phone on file). Confirm it goes straight to the dashboard — the confirm-phone flow does not fire a second time.
