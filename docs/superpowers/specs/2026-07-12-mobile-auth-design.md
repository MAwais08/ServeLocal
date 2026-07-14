# Mobile Auth Flow — Design Spec

## Context

Mobile Foundation (`docs/superpowers/specs/2026-07-09-mobile-foundation-design.md`, plan `docs/superpowers/plans/2026-07-09-mobile-foundation.md`) is merged to `main`: a runnable Flutter app with Riverpod session state, go_router auth-gated navigation, a dio client + auth interceptor, secure token storage, and two bare placeholder screens (`home_placeholder`, `signed_out_placeholder`). This is the next sub-project: replacing `signed_out_placeholder` with the real client-facing login/signup flow.

The approved design (`Design/ServLocal App (standalone).html`) shows this flow as screens **B** (Sign In), **C**/**E** (Create Account, 2 steps), **O** (Verify Phone), and **J** (Forgot Password). A separate, much larger worker-registration flow (screens 07/08/08b/F, including Stripe subscription checkout) exists in the same prototype but is **out of scope** for this sub-project — it becomes its own future sub-project.

## Goal

A client can sign up (name, email, phone, password), verify their phone via OTP, optionally set their location, sign in on a return visit, and recover a forgotten password — all wired against the real backend, replacing `signed_out_placeholder` with real screens.

## Backend changes required

This sub-project is not mobile-only; it requires two backend changes first:

1. **`POST /api/auth/signup`** — extend `signupSchema` to accept `phone` (E.164, reusing the existing regex from `sendOtp`/`verifyOtp`), enforce uniqueness (409 on collision, same shape as the existing email-uniqueness check), store `phone` + `phoneVerified: false` on creation (`User.phone`/`phoneVerified` already exist in the schema — no migration needed for this part). After creating the user, call the existing `requestOtp(phone)` so a code is already in flight. Response shape (token + user) is unchanged.
   - This incidentally closes the previously-documented gap where `verifyOtp`'s `updateMany({ where: { phone } })` silently no-ops if no `User` row has that phone yet — after this change, the row always exists (with that phone) before verification is attempted.
2. **New password-reset endpoints**, mirroring the existing `OtpCode`/`otp.service.ts` pattern exactly:
   - New model `PasswordResetCode { id, email, code, expiresAt, used Boolean @default(false), createdAt }` (new migration).
   - `POST /api/auth/password-reset/request` — `{ email }` → always `200` regardless of whether the email exists (avoids leaking account existence), generates a 6-digit code + 5-minute expiry, stores it, and **console-logs it** (the same no-email-service fallback this codebase already uses for OTP when Twilio credentials are empty — no new third-party service is introduced by this plan).
   - `POST /api/auth/password-reset/confirm` — `{ email, code, newPassword }` → validates the code (matching, unused, unexpired), updates `passwordHash` via bcrypt, marks the code used. `400` on any mismatch (don't distinguish "wrong code" from "expired" in the response, to avoid aiding brute-force).
   - **Deliberate deviation from the design's copy**: the prototype shows "we sent a reset link to your email" (a clickable link). Since there's no email delivery, the mobile flow instead has the user manually enter a code — the same UX shape as phone OTP verification, just keyed by email instead of phone. Actual delivery (email or SMS) is a follow-up decision once a real provider is chosen; this plan only stubs the code generation + console-log, consistent with how OTP already behaves without Twilio configured.

## Mobile screens & navigation flow

```
/sign-in ──(no account)──────> /create-account ──> /verify-phone ──> /location ──> /home
   │                                                                                    ▲
   │◄──(existing account, just signs in)───────────────────────────────────────────────┘
   │
   └──> /forgot-password ──> /reset-password (code + new password) ──> /sign-in
```

- **`/sign-in`** (`lib/features/auth/sign_in_screen.dart`): email + password, "Sign In", "Forgot password?" link, "Create account" link. On success, the screen writes the token via `TokenStorage` and flips `authNotifierProvider` to logged-in — the router's existing `redirect` callback (unchanged from Foundation) takes it to `/home` automatically.
- **`/create-account`** (`create_account_screen.dart`): full name, email, phone, password. On success: same token/state handling as Sign In, then explicit `context.go('/verify-phone', extra: phone)` (not the router's default redirect target, since this destination is auth-flow-specific).
- **`/verify-phone`** (`verify_phone_screen.dart`): 6-digit code entry, "Resend code" (re-calls send-OTP), "Verify" (calls confirm-OTP) → `/location`. Includes a "Skip for now" affordance — verification is non-blocking (the user is already logged in via the token from signup), so nobody should get stuck here if SMS delivery is slow/flaky.
- **`/location`** (`location_screen.dart`): single free-text field (matches the existing `User.location`/`WorkerProfile.serviceArea` precedent — no geocoding, no structured address), "Find Pros Near Me" → `PATCH /api/users/me` → `/home`. Also skippable (the field is nullable).
- **`/forgot-password`** (`forgot_password_screen.dart`): email entry → always-`200` confirmation copy ("If that email exists, we've sent a code") → `/reset-password`.
- **`/reset-password`** (`reset_password_screen.dart`): code + new password + confirm-password fields → on success, back to `/sign-in`.

## Mobile architecture

- **`AuthRepository`** (`lib/features/auth/auth_repository.dart`, new — Foundation only has the raw dio client, no repositories yet): `signIn()`, `signUp()`, `sendOtp()`, `verifyOtp()`, `requestPasswordReset()`, `confirmPasswordReset()`. Each method is a thin typed wrapper over a dio call. Exposed via a Riverpod `Provider`, consuming the existing `apiClientProvider` from Foundation.
- **Session handling reuses Foundation's `AuthState`/`AuthNotifier` unchanged.** No new auth-flow-specific state class: on `signIn`/`signUp` success, the calling screen writes the token via the existing `tokenStorageProvider` and updates `authNotifierProvider` directly (mirroring how `checkStoredSession()` already sets state).
- The Location screen's `PATCH /api/users/me` call is a method on `AuthRepository` (not a separate `UserRepository` — one small extra method doesn't justify a second repository class yet).
- **Wizard state**: none. Each screen is independent and calls its own endpoint immediately; data that must cross screens (e.g. the phone number, for the Verify Phone screen) travels via go_router's `extra` parameter, not a shared notifier. The backend already supports each step as an independent call, so no client-side accumulation is needed.

## Error handling

- Field-level (400/Zod) validation errors surface inline under the relevant form field.
- Specific, human-readable messages per status: `401` (bad credentials on Sign In), `409` (email or phone already registered on Create Account), `400` (invalid/expired OTP or reset code) — never a generic "Something went wrong."
- Network/timeout errors (dio) get a retry-affordance snackbar. A small shared `ApiErrorText` widget (or equivalent) centralizes this instead of repeating per-screen logic.

## Testing

- **Backend**: full Jest/Supertest coverage (real Neon DB, per project convention) for the extended signup (success with phone, duplicate email, duplicate phone, invalid E.164) and the new password-reset endpoints (always-200 request behavior, confirm success/expired/wrong-code/already-used), plus a regression test confirming `verifyOtp` now correctly flips `phoneVerified` for a freshly-signed-up user.
- **Mobile**: widget tests per screen covering the states that matter (invalid form blocks submit, success navigates correctly, server error surfaces the right message) — smoke-level, matching Foundation's testing bar, not exhaustive UI coverage. `AuthRepository` gets unit tests against a mocked dio adapter (same technique as Foundation's existing interceptor tests) — no real network calls in tests.

## Explicitly out of scope

- Worker registration + subscription checkout (screens 07/08/08b/F) — separate future sub-project.
- Google/Apple social sign-in (OAuth) — already a documented, deliberately deferred backend gap.
- Real email/SMS delivery for password-reset codes — stubbed to console-log for now; picking a real provider is a follow-up decision.
- Any screens beyond this flow (client browsing/booking, chat, job marketplace, account/settings, worker screens).
- Admin 2FA / JWT revocation, background-check integration — unrelated, already-deferred gaps.
- A visible Sign Out affordance — `/home` is still Foundation's bare placeholder screen with no account/settings UI to place a Sign Out button in yet (that arrives with the Client Experience sub-project). Manual verification of the sign-in return path will use a temporary/manual token-clear instead of a real UI action.

## Definition of done

- Backend: signup accepts and stores `phone`; password-reset request/confirm endpoints exist and are fully tested; full backend suite passes.
- Mobile: all six screens (`sign-in`, `create-account`, `verify-phone`, `location`, `forgot-password`, `reset-password`) built and wired into the router, replacing `signed_out_placeholder` as the entry point for a signed-out session.
- `flutter test` passes all new + existing smoke tests.
- Manual end-to-end run: sign up a new client on an emulator against the real local backend, verify phone via the console-logged OTP code, set a location, land on `/home`; then manually clear the stored token (see "Explicitly out of scope") and confirm signing back in via `/sign-in` works.
