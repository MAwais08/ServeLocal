# Phases

Development has run as a sequence of small, plan-per-slice increments under `docs/superpowers/plans/` (each executed via the `superpowers:subagent-driven-development` or `superpowers:executing-plans` skill, with a matching design spec in `docs/superpowers/specs/` where one exists). 29 plans exist as of 2026-08-05, all merged to `main`.

The root `CLAUDE.md`'s "Implementation Plans" section only lists the first 17 (through `2026-07-18-mobile-auth-refactor.md`) plus the two worker-gig plans. The 9 plans in between and after — everything from `2026-07-25` on — aren't mentioned there at all, despite being merged. This file fills that gap and is the more current index; treat `CLAUDE.md`'s plan list as a historical snapshot, not a live one.

## Phase 1 — Backend foundation (2026-07-04 – 2026-07-08)

Built the REST API subsystem-by-subsystem before any frontend existed: auth (signup/login/JWT/phone OTP), user + worker profiles, avatar upload, categories, bookings, worker search, favourites, worker accept/decline/complete + bidirectional reviews, Stripe subscription billing + webhook lifecycle + search-visibility gating, four Admin Backend slices (worker verification, user management, categories, revenue), REST/polling chat (text + image), client `location` field, and the full reverse-marketplace flow (`JobPost` → `JobOffer` → `AppointmentRequest` → `Booking`). See `CLAUDE.md`'s per-plan bullet list for the detailed scope of each — that part of it is still accurate.

**At the end of this phase**, the schema had a single `User` model with a `role` column, not the `Client`/`Worker` split described in [database.md](database.md) — see Phase 3.

## Phase 2 — Mobile foundation, design system, auth (2026-07-09 – 2026-07-18)

Scaffolded `mobile/` as a runnable Flutter app (go_router, Riverpod, dio, `flutter_secure_storage`), built a real client auth flow (sign in / create account / verify phone / location / forgot+reset password), then a full design-system foundation (`lib/core/theme/`, `lib/core/widgets/`) and refactored the 8 auth screens onto it.

**None of this mobile architecture survives in the current codebase.** Riverpod, go_router, dio, `flutter_secure_storage`, and the entire `lib/core/` tree are gone — see [architecture.md](architecture.md#mobile) for what replaced them and why. The design-system *values* (token measurements, radius-14 CTA, etc.) may still be reflected in `theme.dart`, but the file structure and state-management approach this phase built do not exist anymore. `CLAUDE.md`'s "Mobile Design System" section documents this superseded architecture as if current — it isn't.

## Phase 3 — Auth rebuild + client/worker table split (2026-07-25 – 2026-07-28)

Not documented in `CLAUDE.md` at all. In order:

1. **`2026-07-25-firebase-phone-auth`** — adds Firebase Phone Auth end-to-end (`firebase_auth` in Flutter, `firebase-admin` + `POST /api/auth/verify-firebase-token` on the backend), sitting alongside the original Twilio-SMS OTP path rather than replacing it outright.
2. **`2026-07-25-mobile-auth-integration`** — rewrites the mobile auth wiring to a `TokenStorage` (`SharedPreferences`, not `flutter_secure_storage`) + `ApiClient` + `AuthService` + `SessionState` shape under `Provider` — this is the point where the mobile app moved off the Phase 2 Riverpod/dio/go_router stack.
3. **`2026-07-26-client-and-worker-tables-separation`** — an intermediate step: adds a `ClientProfile` model 1:1-linked to the still-existing `User` table.
4. **`2026-07-26-standalone-clients-and-workers-tables`** — the real cutover: replaces `User` outright with the standalone `Client`/`Worker` tables that [database.md](database.md) documents today. This is also where the `role`-derived-from-table-lookup pattern in [security.md](security.md#admin-role-is-currently-unreachable) originates — and where the only implicit path to an `ADMIN` role quietly disappeared.
5. **`2026-07-26-worker-registration-integration`** — wires the multi-step worker registration flow live, including a `POST /api/subscriptions/mock-trial` endpoint (`requireAuth`-gated, still present in `subscriptions.routes.ts`) that sets a worker's `subscriptionStatus` to `TRIALING` without a real Stripe checkout — a dev/demo shortcut around the real Stripe flow from Phase 1, not a replacement for it.
6. **`2026-07-28-social-signin-complete-profile`** — makes phone verification + profile completion mandatory (no skip) for a brand-new or phone-less Google sign-in, reusing the existing email-signup screens via a `SignupController.isCompletingSocialProfile` flag rather than building new ones.

## Phase 4 — Live-wiring the client experience (2026-07-29 – 2026-08-03)

Also undocumented in `CLAUDE.md`. This is where client-facing mobile screens moved off `dummy_data.dart`/`mock_data.dart` onto the real API, and where the client navigation shell was redesigned:

- **`2026-07-29-client-navigation-redesign`** — 5-tab client bottom nav (Home, Explore, Jobs, Chats, Account), defined as a `ClientTab` enum in `lib/widgets/nav_bars.dart`. This appears to resolve the "`AppBottomNav` has 4 tabs, shells render 5" mismatch `CLAUDE.md` flags as an open product question — confirm the resolution matches intent before assuming it's fully settled.
- **`2026-07-30-gig-marketplace-connections`** — mobile-only state/UI wiring fixes (gig persistence, cancellation, chat threading, profile honesty) — explicitly *no backend changes*, still against the mock-data architecture per its own plan text.
- **`2026-07-31-worker-gig-backend`** and **`2026-07-31-mobile-gig-integration`** — covered in `CLAUDE.md`: the `/api/gigs` backend slice and its mobile wiring.
- **`2026-07-31-client-booking-integration`** — wires the client direct-booking flow (`booking_time_screen.dart`, `booking_summary_screen.dart`, `my_bookings_screen.dart`) to the live `/api/bookings` endpoints.
- **`2026-08-03-gig-booking-visual-refresh`** — visual polish pass (photo-hero gig cards, `SLStatusStepper` on bookings, swipe-to-message, count-up stats, confetti on genuine job completion). Confirmed **complete**: `.superpowers/sdd/2026-08-03-gig-booking-visual-refresh/progress.md` records all 10 tasks done, final verification `flutter analyze` 0 issues / `flutter test` 76/76, plus a manual browser pass of the signup→booking flow. This is the most recent merged plan and matches the current git log (`9c9bd43`, `7be1882`, etc.).

## Not yet planned

Per `CLAUDE.md`, still unwritten: Admin Dashboard/Disputes/Settings sections, a real-time/WebSocket presence layer for chat, voice/location message types, Apple Sign-In, admin 2FA/JWT revocation, background-check integration. Given Phase 3 quietly removed the only path to an `ADMIN`-role JWT (see [security.md](security.md)), **any future admin-facing plan should treat "how does an admin authenticate" as an open design question**, not an already-solved one — the existing `requireAdminAuth` middleware and four admin route slices are fully built but currently unreachable by any real login flow.

## Current verification bars

| Subsystem | Command | Last confirmed result |
| :--- | :--- | :--- |
| Backend | `cd backend && npm test` | Not re-run for this doc; `CLAUDE.md`'s "241 passing" figure predates the Phase 3 table split and is known-stale — `backend/tests/admin.test.ts` fails at least 1 test today (see [security.md](security.md)). Re-run before trusting either number. |
| Mobile | `cd mobile && flutter analyze` | 0 issues (per the visual-refresh plan's Task 10, 2026-08-03) |
| Mobile | `cd mobile && flutter test` | 76 passing, 15 files (per the same Task 10 verification) |
