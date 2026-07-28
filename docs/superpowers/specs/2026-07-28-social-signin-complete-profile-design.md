# Complete-Profile Step for New Social Sign-Ins

## Overview

Google Sign-In (via `AuthService.signInWithGoogle()` → backend `POST /api/auth/google`) already creates a real `Client`/`Worker` row for a brand-new user and signs them straight into the dashboard. Because Google never supplies a phone number, that new account has no `phone` on file — and if the role was "pro," no real trade/category/documents/subscription either. This spec adds a mandatory completion step, reusing the exact same screens the email signup flow already uses, so a new social sign-in ends up with an equivalently complete profile.

Apple Sign-In is out of scope here — it's still the pre-existing mock stub (`AuthService.socialSignIn`), not real authentication, so this design only has an observable effect on the Google path today. Whenever Apple is wired to real auth, it plugs into the same mechanism with no changes needed.

## Trigger & Detection

No new "is this a new user" flag is introduced. Immediately after `signInWithSocial()` succeeds in `sign_in_screen.dart`, check `session.user?.phone.trim().isEmpty ?? true`:
- `true` → profile is incomplete (covers a brand-new Google account today, and, as a side effect, any pre-existing account that somehow has no phone on file) → navigate into the completion flow below instead of the dashboard.
- `false` → unchanged existing behavior (straight to `Routes.workerDashboard` / `Routes.home`).

## Route Sequence

```
[social sign-in succeeds, phone empty]
        -> ConfirmPhoneScreen (NEW)              enter phone number
        -> VerifyPhoneScreen (existing, reused)  Firebase SMS OTP, same UX as email flow
        -> (client)  PreferencesScreen (existing, reused)     categories + location + avatar
        -> (worker)  WorkerRegistrationScreen @ step 3 (existing, reused)  avatar + trade + location + gov ID + insurance docs
        -> (worker)  WorkerPlanScreen (existing, reused)      mock Stripe plan/payment, unchanged
        -> dashboard
```

Both existing destinations (`Routes.preferences`, `Routes.workerRegistration` with `{'step': 3}`) are already reachable exactly this way from the email flow's `VerifyPhoneScreen`, so no new routing capability is needed there — only a new entry point (`ConfirmPhoneScreen`) and a mode flag so the reused screens skip account (re-)creation.

## Mode Flag

Add `bool isCompletingSocialProfile` to `SignupController`, defaulting to `false`.
- Set to `true` when `ConfirmPhoneScreen` is entered.
- Reset to `false` whenever a normal signup flow starts (`CreateAccountScreen`/`WorkerRegistrationScreen` step 1), so the flag can't leak into a later, unrelated signup attempt in the same app session.
- Read via `context.read<SignupController>().isCompletingSocialProfile` at each of the three branch points below — chosen over threading a route argument through every `Navigator.pushNamed` call, since a single flag read at each branch is harder to accidentally drop than remembering to pass an argument at every push site.

## Backend Changes

### `PATCH /api/users/me` (`users.controller.ts`) — extend, don't replace

Add one optional field to `updateCurrentUserSchema`:

```ts
firebaseIdToken: z.string().optional()
```

In `updateCurrentUser`, when `firebaseIdToken` is present alongside `phone`:
1. Verify it via the existing `verifyFirebaseIdToken` (Firebase Admin SDK, already used by `verifyFirebaseTokenHandler`).
2. Require the decoded `phone_number` to match the submitted `phone` (E.164 string equality). Mismatch, invalid, or expired token → `401`, no write performed.
3. On match, update `phone` **and** `phoneVerified: true` in the same Prisma call.

When `firebaseIdToken` is absent, behavior is byte-for-byte unchanged (existing callers — e.g. account settings — keep updating `phone` with format validation only, no verification flag flip). Route stays behind the existing `requireAuth` middleware (confirmed already applied in `users.routes.ts`).

No other backend endpoint changes. `googleAuth`, `createWorkerProfile`, avatar upload, and `startMockTrial` are reused as-is.

## Mobile Changes

### New screen: `confirm_phone_screen.dart`

Single phone field, same `SLTextField` + `Validators.phone` pattern as `create_account_screen.dart`'s phone field (same prefix/format — no attempt to fix the existing +92-vs-E.164-US display mismatch; out of scope). On submit: writes into `signup.draft.phone`, sets `SignupController.isCompletingSocialProfile = true`, pushes to `Routes.verifyPhone`.

### `verify_phone_screen.dart` (existing, reused)

Unchanged Firebase SMS OTP UX. In `_verify()`, branch on the mode flag:
- **Completion mode**: skip `signup.submit()` entirely (it would call `POST /auth/signup` against an email that already exists). Instead call `AuthService().updateProfile(phone: ..., firebaseIdToken: idToken)` (new thin wrapper over the extended `PATCH /api/users/me`). On failure, block with `slSnack` — same as the existing wrong-code handling — the user must not proceed without a phone actually attached.
- **Normal mode**: unchanged.
- Both modes continue to the same next screen: `Routes.preferences` (client) or `Routes.workerRegistration` with `{'step': 3}` (worker) — this part of `_verify()` needs no change since the destinations are identical either way.

### `preferences_screen.dart` (client, existing, reused)

Same categories/location/avatar UI.
- Avatar picker: if no local bytes picked yet and `session.user?.avatarUrl` is set, show it via `Image.network` instead of the blank placeholder icon — same tap-to-replace interaction, so picking a new photo still overrides it exactly as today.
- `_finish()`: in completion mode, skip `signup.submit()`. Still call the existing `uploadAvatar`/`session.updateLocation`. Finish by re-fetching `GET /api/users/me` and adopting that (`AppUser.fromJson`) instead of `signup.draft.toUser(role)` — the draft never had a real name/email/id for a social user, so building an `AppUser` from it would clobber the correct, already-signed-in session with a hollow one. Normal-mode behavior is untouched.

### `worker_registration_screen.dart` step 3 (worker, existing, reused)

Same avatar/trade/location/docs UI, same `Image.network`-default avatar change as above.
- `_continueStep3()` already doesn't call `signup.submit()` (it calls `createWorkerProfile` + doc uploads directly), so the only change needed is the same session-refresh fix: replace `session.adopt(signup.draft.toUser(UserRole.pro))` with a `GET /api/users/me` refresh in completion mode.

### `worker_plan_screen.dart` (worker, existing, reused)

No changes. Already calls `AuthService().startMockTrial()` regardless of how the user got there.

## Error Handling

- Phone-attach failure (mismatch, network) at the verify-phone step: blocks progression with a `slSnack` error. The user cannot reach preferences/step-3 without a phone actually recorded.
- Final session-refresh (`GET /api/users/me`) failure at the end of preferences/step-3: non-fatal — fall back to the session's existing (already-valid, if incomplete) user rather than blocking, matching this codebase's existing best-effort pattern for secondary calls (`worker_registration_screen.dart` already catches and proceeds on profile/doc-upload errors today).
- Known, accepted edge case (not solved by this design): if the user quits mid-flow after phone verification but before finishing preferences/step-3, `phone` is already attached, so `phone.isEmpty` won't re-trigger the flow on next launch — they'd land on the dashboard with an unfinished profile. The existing email-signup flow has the identical property today (the account and JWT already exist by the time `VerifyPhoneScreen` hands off to `PreferencesScreen`), so this isn't a new gap.

## Testing

- Backend: extend the users/auth test suite —
  - Valid `firebaseIdToken` + matching `phone` → `200`, `phoneVerified: true`.
  - Mismatched phone → `401`, no write.
  - Invalid/expired token → `401`, no write.
  - No `firebaseIdToken` provided → unchanged existing behavior (format-only phone update).
- Mobile: new widget test for `confirm_phone_screen.dart`; review `auth_flow_test.dart` for navigation-sequence assertions that need updating for the new branch; `flutter analyze` must stay at the current 2-issue baseline.
- The real Google OAuth popup can't be driven by an automated test, so the end-to-end new-user path (confirm-phone → verify → preferences/worker-step-3+plan → dashboard) is verified manually in a browser, consistent with how the Google Sign-In work earlier this session was verified.

## Out of Scope

- Apple Sign-In (still a mock stub — see `AuthService.socialSignIn`).
- Fixing the pre-existing +92-prefix-vs-US-E.164 display inconsistency in phone fields.
- Solving the mid-flow-abandonment edge case described above — it's a pre-existing property of the mandatory signup flow, not introduced here.
- Any change to `worker_plan_screen.dart` / the mock-trial Stripe flow itself.
