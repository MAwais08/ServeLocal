# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Status

The backend has seven merged subsystems: auth (signup/login/JWT, phone OTP, and suspended-account login rejection), user + worker profiles (including a free-text `location` string on `User`, settable via `PATCH /api/users/me`), avatar upload, marketplace core (categories — with an admin-hideable `active` flag — bookings, worker search, favourites), worker operations (accept/decline/complete-job, bidirectional reviews, aggregate rating), worker subscription billing (Stripe checkout, webhook-driven lifecycle, invoices, and search/profile visibility gated by subscription status and suspension), chat (client↔worker text and image messaging — undirected `Conversation` between any two non-admin users, `Message` history with optional `imageUrl`, inbox with unread counts, mark-as-read), a job marketplace / reverse-marketplace flow (a client posts a job with no specific worker chosen as a `JobPost`; verified workers browse it and send a `JobOffer`; the client accepts one — auto-declining the rest — and the accepted worker proposes an `AppointmentRequest`; confirming it creates the real `Booking`), and four slices of the Admin Backend (worker verification: list/approve/reject; user management: list/search workers+clients, suspend/unsuspend any non-admin account; categories: create/edit/hide/show with worker+job stats; revenue: MRR/subscriber summary, monthly revenue history, transaction listing — all read-only). Every async route handler is wrapped in an error-handling middleware (`asyncHandler` + a terminal Express error handler in `app.ts`), so a failed external call (e.g. a Cloudinary upload) returns a clean `500` instead of hanging the request. Full Jest test suite: 227 tests, all passing.

`mobile/` is a runnable Flutter app (feature-first). `lib/core/` holds shared plumbing — `api/` (dio client + auth interceptor + `dummy_data.dart`), `router/` (go_router, auth-gated redirect), `storage/` (secure JWT storage), `theme/` (the design system's four token files), and `widgets/` (ten shared widgets). `lib/features/` holds screens: `auth/` (the full sign-in/signup/verify-phone/location/password-reset flow), `client/`, `worker/`, `splash/`, and a dev-only `dev/` component gallery. Flutter test suite: 86 tests, all passing.

Two things about `mobile/` that are easy to get wrong:

- **All 41 screens are already implemented, but only `auth/` talks to the backend.** Every `client/` and `worker/` screen renders from `lib/core/api/dummy_data.dart`. Wiring them to the real API is a separate, not-yet-written slice — don't assume a screen is live just because it exists.
- **The design system exists, but the screens have not been refactored onto it yet.** `lib/core/theme/` + `lib/core/widgets/` landed as slice 1 of 6; slices 2–6 (refactoring the auth, client, and worker screens onto it) are unwritten. So screen files still contain inline `TextStyle`s and hex literals. That is expected, not a bug to fix ad hoc — see the Mobile Design System section below.

`lib/features/home_placeholder/home_placeholder_screen.dart` is dead code: nothing routes to it or imports it. It survived from the mobile-foundation slice. Safe to delete whenever convenient.

`admin/` and `website/` do not exist yet — designed and approved, not yet scaffolded. Do not assume `admin/`/`website/` exist — check before referencing paths inside them.

## Backend Commands

Run from `backend/`:

```
npm install          # first-time setup
npm run dev           # start dev server (ts-node + nodemon), reads backend/.env
npm test              # run the full Jest suite (requires backend/.env with a real DATABASE_URL — tests hit the real Neon Postgres database, not a mock)
npx jest tests/auth.test.ts   # run a single test file
npm run build          # tsc compile to dist/
npx prisma migrate dev --name <name>   # add a new migration after editing prisma/schema.prisma
npx prisma studio       # browse the database
```

`backend/.env` is gitignored and must be created from `backend/.env.example` — it needs a real Neon PostgreSQL `DATABASE_URL` and a `JWT_SECRET` at minimum. `TWILIO_*`/`CLOUDINARY_*`/`STRIPE_*` can stay empty for local dev (OTP falls back to console-logging the code; avatar/chat-image uploads and Stripe subscription checkout are only exercised via mocked tests, never real Cloudinary/Stripe calls).

## Mobile Commands

Run from `mobile/`:

```
flutter pub get                        # first-time setup
flutter test                            # run the full widget/unit suite (86 tests, no backend needed)
flutter test test/core/widgets/pill_test.dart   # run a single test file
flutter analyze                         # static analysis
flutter run                             # run on a connected device/emulator
```

`flutter analyze` currently reports **18 issues, all pre-existing `deprecated_member_use` infos** for `withOpacity` in screen files. That count is the working baseline — a change that raises it introduced something new. Those specific infos are deliberately left alone; they get fixed per-screen as slices 2–6 refactor each screen (use `Color.withValues(alpha: …)` in any new code).

The project targets Android + iOS only — there is no `web/` directory. If you need a browser to eyeball a screen, `flutter create . --platforms web` generates the scaffolding; treat it as throwaway and remove `web/` (and revert `.metadata`) afterwards rather than committing it.

## What ServLocal Is

A zero-commission local services marketplace (like TaskRabbit/Thumbtack) for the US market. The differentiator: workers pay a flat $5/month subscription to be listed; clients pay workers directly in cash for completed jobs. The platform never touches job payments — the only payment integration in scope is worker subscription billing (Stripe).

## Non-Negotiable Business Constraints

These apply across every subsystem and should not be silently relaxed when implementing features:

- **No commission, ever.** Never build an endpoint or flow that processes a payment between a client and a worker. The only money the platform handles is the worker's $5/month subscription via Stripe.
- **US market**: phone numbers are validated/stored in E.164 format (`+1XXXXXXXXXX`); currency is always USD.
- **Cash-first UX**: booking/job flows should surface "pay in cash directly to the worker" messaging rather than hiding it.

## Where the Approved Design Lives

The full UI (41 app screens + admin panel + marketing site) was designed and approved via Claude Design, exported as three standalone interactive HTML prototypes, tracked in this repo under `Design/`:

- `Design/ServLocal App (standalone).html` — auth, client, worker, reverse-marketplace screens
- `Design/ServLocal Admin (standalone).html` — Dashboard, Worker Verify, User Management, Disputes, Revenue, Categories, Settings
- `Design/ServLocal Website (standalone).html` — marketing site

Before implementing a screen or endpoint, open the relevant prototype (e.g. serve it locally and view in a browser) to confirm exact copy, fields, and flow instead of guessing.

## Mobile Design System

`mobile/lib/core/theme/` + `mobile/lib/core/widgets/` are the single source of styling truth. Every value was measured from the rendered `Design/ServLocal App (standalone).html` prototype (scoped to its 41 phone frames, so the mockup's bezel and gallery-caption chrome are excluded).

- `app_colors.dart` — semantic, **light-only** tokens (`teal`, `background`, `surface`, `textPrimary`, `border`, tints…).
- `app_typography.dart` — 7 roles. Poppins for display/titles, Inter for body/labels.
- `app_spacing.dart` — `AppSpacing` (4pt grid), `AppRadius`, `AppShadows`.
- `app_theme.dart` — assembles `ThemeData`: `textTheme` plus button/input/card/appBar/divider themes. Defines no tokens of its own.
- `widgets/` — `PrimaryButton`/`SecondaryButton`, `AppTextField`, `AppCard`, `Pill`, `AppFilterChip`, `SectionHeader`, `Avatar`, `WorkerCard`, `AppBottomNav`.

Rules that must keep holding:

- **Light mode only.** The approved design defines no dark mode. There is no `AppTheme.dark` and no `AppColors.dark*`; `main.dart` pins `themeMode: ThemeMode.light`. Do not reintroduce a dark theme without designing one first — the previous one was reverse-engineered from the prototype's phone-bezel color and shipped an unreadable dark-mode UI.
- **No hex literals in `lib/core/widgets/`.** Colors, sizes, radii, and shadows come from the token files.
- **The primary CTA is radius 14 (`AppRadius.card`), not a pill.** `AppRadius.pill` (99) is for badges, chips, and avatars only. The original spec called the CTA a "pill"; measuring the prototype disproved it.
- **Never put `minimumSize` on a global button theme.** `Size.fromHeight(h)` is `Size(double.infinity, h)` — an infinite *minimum width* — so every `ElevatedButton` that doesn't set its own size silently stretches to full width. This shipped once and stretched two compact buttons on `client_home_screen` and `worker_job_screens`. Full-width belongs in `PrimaryButton`/`SecondaryButton`, which set it per size.

The type scale is a deliberate, approved deviation from the design: the prototype uses 14 sizes including half-pixels (`12.5px`, `13.5px`), normalized here to 7 roles with a 12px floor (the design's 11px text, used 147 times, is below comfortable mobile legibility). Text therefore sits slightly off the prototype on most screens by design — that is not drift to "correct".

A dev-only component gallery lives at `/dev/gallery` (`lib/features/dev/component_gallery_screen.dart`) for visually diffing the widgets against the prototype. It is registered and auth-bypassed only under `kDebugMode`, so it does not ship in release builds.

## Planned Architecture

One backend is meant to serve three separate frontends:

```
backend/   Node.js + Express + TypeScript REST API, PostgreSQL via Prisma
mobile/    Flutter app (Android + iOS) — client + worker experience
admin/     Next.js internal ops dashboard
website/   Next.js marketing site
```

Only `backend/` exists so far. It was built first since the mobile app and admin panel both depend on its API contracts.

Backend layering: `routes` (URL → controller) → `controllers` (HTTP request/response) → `services` (business logic reused across controllers, e.g. `otp.service.ts`, `twilio.service.ts`, `cloudinary.service.ts`, `stripe.service.ts`) → `lib/prisma.ts` (the one Prisma client singleton, used everywhere for data access). Zod schemas are defined inline at the top of each controller file (e.g. `createBookingSchema` in `bookings.controller.ts`) — `validators/auth.validators.ts` is a legacy exception from the earliest slice of the backend, not a pattern other subsystems follow; don't go looking for a matching `validators/` file elsewhere. Tech choices: TypeScript (`strict: true`), Express, Prisma + PostgreSQL (hosted on Neon), Zod for validation, JWT + bcrypt for auth, Twilio for phone OTP (falls back to console-logging the code when Twilio credentials are empty), Cloudinary for file uploads, Stripe for worker subscription billing, Jest + Supertest for testing (tests run against the real Neon database, not mocks — the only external calls mocked anywhere in the suite are Cloudinary uploads in `tests/avatar.test.ts` and `tests/chat.test.ts`, and the entire Stripe service in `tests/subscriptions.test.ts`).

Known, accepted gaps in the current backend (tracked for follow-up plans, not bugs to silently "fix"):
- Google/Apple Sign-In is not implemented — needs OAuth app credentials from Google Cloud Console / Apple Developer portal first (a manual prerequisite, not just code).
- `verifyOtp` (`src/controllers/auth.controller.ts`) marks a phone verified via `prisma.user.updateMany({ where: { phone }, ... })`, which silently no-ops if no User row has that phone yet — there's no "attach phone to an existing account" endpoint. Don't assume phone verification is wired into the signup flow yet.
- `GET /health` is intentionally unprefixed (not under `/api`) — this is accepted as standard health-check practice, not an oversight.
- Admin auth has no 2FA and no separate login endpoint — `requireAdminAuth` middleware just checks `role === 'ADMIN'` on the existing JWT issued by `/api/auth/login`. Accepted risk: a revoked admin's existing JWT stays valid until its 7-day expiry (no server-side revocation list).
- Worker verification has no background-check integration and no "In Review" intermediate status — admins can only set `APPROVED`/`REJECTED` on whatever a worker already submitted at profile-creation time.
- Suspending a user does not revoke their already-issued JWT — it only blocks future logins (checked in `login`) and, for workers, hides them from search/profile. A user suspended mid-session keeps working until their token's natural 7-day expiry. Same accepted-risk shape as the admin-JWT-staleness gap above.
- The admin User Management endpoints have no "+Invite Worker" flow — shown in the design mockup, but the prototype's own button has no wired modal/form (no field spec to build from), and this codebase has no email-sending service configured (only Twilio SMS and Cloudinary exist) to deliver an invite through. Deliberately deferred alongside OAuth/2FA/background-check integration, not silently dropped.
- Categories are never hard-deleted — an admin can only hide (`Category.active = false`) one, never delete it, since `WorkerProfile.categoryId` would otherwise orphan or block on the FK. Hiding a category doesn't retroactively affect workers already assigned to it (their profile/search visibility is unaffected) — it only removes the category from public browsing and blocks it from being assigned to *new* worker profiles.
- The admin Revenue endpoints deliberately omit churn rate, "vs last month" trend comparisons, revenue forecasting, and refund tracking — none are honestly computable from this schema (no historical snapshot table exists for trends/churn; `InvoiceStatus` has no `REFUNDED` value and no webhook handles refund events). `mrr` is computed as `activeSubscriberCount * $5` (the flat fee), not summed from `Invoice` history.
- Chat is REST/polling only — there is no WebSocket or push-notification infrastructure, so clients must poll `GET /api/conversations` and `GET /api/conversations/:id/messages`. `Message` supports text, image (`content`/`imageUrl`, mutually exclusive), and two structured card types tied specifically to the job marketplace flow below (`jobOfferId`/`appointmentRequestId` — exactly one of the four is ever set per message). A quote or appointment card only ever originates from that job-marketplace flow, not as a freeform message type any user can send in any conversation. Still deliberately excluded: voice/location message types, an "online now" presence indicator, real-time delivery (still REST/polling only), and the design's "Bookings" filter tab on the inbox (correlating a conversation to a specific booking is ambiguous with no explicit requirement to resolve it). Chat also applies no `User.suspended` or `WorkerProfile.subscriptionStatus` gate — consistent with how those gates already only affect discovery (search/profile) and login, never existing bookings/reviews/favourites; a suspended user or lapsed-subscription worker with a still-valid JWT can keep messaging until their token's natural expiry, the same accepted-risk shape as the suspension/admin-JWT-staleness gaps above.
- The job marketplace's `POST /api/appointments/:id/confirm` has a narrow TOCTOU race: its "is this still pending" and "does this offer already have a confirmed appointment" checks run before (not inside) the transaction that actually confirms the request and creates the `Booking`. Two concurrent confirm calls (a double-click, or two different pending `AppointmentRequest`s for the same offer) could theoretically both pass their guards and each create a `Booking` — there's no DB-level unique constraint limiting an offer to one `Booking`. Same accepted-risk shape as this project's other read-then-write races (e.g. `cancelBooking`), flagged separately here because the consequence is a duplicate durable record rather than just a stale status flip.
- `signup` (`src/controllers/auth.controller.ts`) calls `await requestOtp(phone)` after `prisma.user.create` has already durably persisted the account, with no try/catch. If the OTP send throws — which it will for a real Twilio failure in production, since `sendSms` only silently no-ops when `TWILIO_*` env vars are empty — the request 500s even though the account and its JWT already exist; the client never receives the token, and a retry with the same email/phone then hits the 409 duplicate path with no way to recover it except a separate `/api/auth/login` call. The user can still get a fresh OTP via the mobile app's "Resend code" action on the Verify Phone screen once they're logged in. Same accepted-risk shape as this project's other side-effect-before-response gaps (e.g. the Cloudinary-upload 500s noted above) — flagged separately here because the durable side effect is account creation, not just an upload.
- `validatePasswordResetCode` (`src/services/password-reset.service.ts`) has a narrow TOCTOU race: it does a `findFirst({ where: { used: false, ... } })` check and a separate `update({ data: { used: true } })` call rather than a single atomic operation. Two concurrent `confirmPasswordReset` requests using the same still-valid code could both pass the `findFirst` check before either applies the `update`, letting the code be consumed twice (a double password-reset race) — there's no DB-level constraint preventing a second use once the first request's `update` hasn't yet landed. Same accepted-risk shape as this project's other read-then-write races (e.g. the job marketplace's `POST /api/appointments/:id/confirm`, `cancelBooking`).

## Implementation Plans

Detailed, TDD-style, task-by-task implementation plans live in `docs/superpowers/plans/`. Each plan is scoped to one subsystem slice and is meant to be executed via the `superpowers:executing-plans` or `superpowers:subagent-driven-development` skill, not just read as a design doc.

- `2026-07-04-backend-foundation.md` — DONE (merged to `main`). Auth (signup/login/phone OTP), user + worker profiles, avatar upload.
- `2026-07-04-marketplace-core.md` — DONE (merged to `main`). Categories, worker-category link, booking lifecycle (create/list/cancel/detail), worker search, favourites.
- `2026-07-05-worker-operations-reviews.md` — DONE (merged to `main`). Worker accept/decline/complete-job, bidirectional reviews, aggregate rating on worker profile endpoints.
- `2026-07-06-worker-subscription.md` — DONE (merged to `main`). Stripe checkout (30-day trial), webhook-driven subscription lifecycle (the webhook is the sole writer of subscription state — never a client-facing endpoint), invoice history, cancel-at-period-end.
- `2026-07-06-admin-worker-verification.md` — DONE (merged to `main`). First slice of the Admin Backend: list/approve/reject worker verification documents. Admin auth reuses the existing JWT (`role: 'ADMIN'` check), no 2FA yet. The design's other six admin sections (Dashboard, User Management, Disputes, Revenue, Categories, Settings) are separate future plans.
- `2026-07-06-subscription-visibility-gating.md` — DONE (merged to `main`). Closes the gap the Worker Subscription plan deliberately deferred: `GET /api/workers/search` and `GET /api/workers/profile/:userId` now only show a worker whose `subscriptionStatus` is `TRIALING` or `ACTIVE`. `INACTIVE` (the default before any Stripe checkout), `PAST_DUE`, and `CANCELLED` are hidden. Existing bookings/favourites/reviews with a worker are unaffected if their subscription later lapses — only discovery is gated.
- `2026-07-06-admin-user-management.md` — DONE (merged to `main`). Second slice of the Admin Backend: `GET /api/admin/users/workers` / `/clients` (searchable, filterable, paginated), `POST /api/admin/users/:userId/suspend` / `/unsuspend` (admins can never be suspended). Suspending blocks future logins (403, checked after password verification) and — for workers — hides them from public search/profile, extending the subscription-visibility gating above. Does not touch bookings/reviews/favourites, does not revoke already-issued JWTs, and does not cancel any existing booking on suspend.
- `2026-07-06-admin-categories.md` — DONE (merged to `main`). Third slice of the Admin Backend: `POST`/`PATCH /api/admin/categories`(`/:id`) (create/edit), `POST /api/admin/categories/:id/hide`/`show` (toggles `Category.active`, never hard-deletes), `GET /api/admin/categories` (admin list with `workerCount`/`jobCount` per category, includes hidden ones). Public `GET /api/categories` and `createWorkerProfile` both now respect `active` — a hidden category disappears from browsing and can't be assigned to a *new* worker profile, with the same 400 error as a nonexistent categoryId. Existing worker profiles on a category that's later hidden are unaffected.
- `2026-07-07-admin-revenue.md` — DONE (merged to `main`). Fourth slice of the Admin Backend, entirely read-only, no schema changes: `GET /api/admin/revenue/summary` (MRR computed as `activeSubscriberCount * $5`, subscriber counts by status, ARPU, trials expiring within 7 days), `GET /api/admin/revenue/monthly` (real `Invoice` data grouped by calendar month, `PAID` only), `GET /api/admin/revenue/transactions` (paginated invoice list with worker name/trade, filterable by status). Deliberately excludes churn rate, period-over-period trends, revenue forecasting, and refund tracking — none are honestly derivable from the current schema.
- `2026-07-07-chat.md` — DONE (merged to `main`). Client↔worker text messaging: `Conversation` model (undirected pair, canonically ordered via `[idA, idB].sort()` so `@@unique([participantOneId, participantTwoId])` behaves as an undirected edge regardless of who initiates) and `Message` model. `POST /api/conversations/start` (idempotent get-or-create, always `200`, blocks admin accounts as either party, no booking relationship required), `GET /api/conversations` (inbox: other participant's info incl. worker `trade`, last message, unread count, sorted by most recent activity), `GET /api/conversations/:id/messages` (paginated history, page 1 = most recent, reversed to ascending), `POST /api/conversations/:id/messages` (send), `POST /api/conversations/:id/read` (marks the other participant's unread messages read, never the caller's own). REST/polling only — see the accepted-gaps list above for what this deliberately excludes (rich message types, quote/appointment cards, presence, real-time, suspension gating).
- `2026-07-07-client-location.md` — DONE (merged to `main`). Adds `User.location String?` (free-text, no geocoding/structured fields — matches the `WorkerProfile.serviceArea` precedent), exposed on the existing `GET /api/users/me` and settable via a new `PATCH /api/users/me`. Closes the client-location half of a previously-documented gap; the "+Invite Worker" half remains deferred (see accepted gaps above).
- `2026-07-07-chat-image-messages.md` — DONE (merged to `main`). Adds `Message.imageUrl` (nullable, mutually exclusive with `content`) and `POST /api/conversations/:id/messages/image` (multipart upload via the existing `uploadBuffer` Cloudinary service, same 5 MB limit as avatar upload). Closes the image half of the previously-queued "rich message types" gap; voice and location messages remain out of scope.
- `2026-07-08-job-marketplace.md` — DONE (merged to `main`). The full "Post a Job" reverse-marketplace flow (design screens Z1–Z4): `JobPost` (client posts a job, no specific worker chosen — category, title, description, photos, urgency, budget), `GET /api/job-posts` Job Board (verified/active/non-suspended workers browse jobs in their own category), `JobOffer` (a worker sends a price/time/message offer — creates a chat conversation + quote-card message; client accepts one, auto-declining the rest and filling the post, or declines individually), and `AppointmentRequest` (the accepted worker proposes a specific date/time/address — a client confirming it creates the real `Booking`, `finalAmount` left unset per the existing direct-booking precedent). Closes the "Quote/Appointment negotiation cards" item, expanded per explicit user direction to include the full reverse-marketplace flow rather than just the chat card types in isolation. Design spec: `docs/superpowers/specs/2026-07-08-job-marketplace-design.md`.
- `2026-07-09-mobile-foundation.md` — DONE (merged to `main`). First mobile-app slice: scaffolds `mobile/` as a runnable Flutter app with navigation, theming, and an API/session layer wired end-to-end against the real backend, no feature screens yet at the time. Riverpod (`Notifier`/`NotifierProvider`, no code generation) holds auth session state (`AuthState`/`AuthNotifier`); go_router handles navigation via a centralized auth-gated `redirect`; dio (with an auth interceptor that signs out on a 401) is the HTTP client; flutter_secure_storage persists the JWT behind a `TokenStorage` wrapper. Ships a splash screen (waits on a `GET /health` check before leaving), a `home_placeholder` screen, and — at the time — a `signed_out_placeholder` screen (later replaced by the real auth flow, see the mobile-auth plan below). Design spec: `docs/superpowers/specs/2026-07-09-mobile-foundation-design.md`.
- `2026-07-12-mobile-auth.md` — DONE (merged to `main`). Second mobile-app slice: replaces Foundation's `signed_out_placeholder` with a real client login/signup flow — Sign In, Create Account, Verify Phone, Location, Forgot Password, Reset Password — wired end-to-end against the backend, extended along the way. Backend: `POST /api/auth/signup` now requires/stores `phone` (E.164) and auto-triggers the existing OTP flow; new `PasswordResetCode` model + `POST /api/auth/password-reset/request` (always `200`, no account-existence leak) and `/confirm` (mirrors `OtpCode`/`otp.service.ts`'s pattern — 6-digit code, 5-minute TTL, `console.log`-stubbed delivery, no real email/SMS provider introduced). Mobile: a new `AuthRepository` (thin dio wrappers over all six new endpoints plus `PATCH /users/me`) feeding into Foundation's `AuthState`/`AuthNotifier` via one addition (`signIn()`); six independent screens using go_router's `extra` parameter (not a shared wizard notifier) to pass data between signup steps; `app_router.dart`'s redirect logic updated so a logged-in session isn't bounced away from the two post-signup routes (`/verify-phone`, `/location`). Worker registration, OAuth (Google/Apple), and a visible Sign Out UI are explicitly out of scope — see the accepted-gaps list above for the two TOCTOU-shaped gaps this plan introduced (unguarded `requestOtp` after user creation; `validatePasswordResetCode`'s double-consume race). Design spec: `docs/superpowers/specs/2026-07-12-mobile-auth-design.md`.

- `2026-07-17-mobile-design-system.md` — DONE (merged to `main`). Slice 1 of 6 of the mobile screen-fidelity programme, and the foundation the other five depend on. All 41 screens were already implemented but read as unprofessional because no design system existed beneath them: `Theme.of(context)` appeared 0 times, with 426 inline `TextStyle`s and 203 hardcoded hex colors, so every screen improvised its own styling. Adds the four token files, a real `ThemeData` (replacing a 47-line stub nothing read), and ten shared widgets — all measured from the approved prototype in a browser. Also fixes a live bug: `main.dart` passed `darkTheme` without setting `themeMode`, so `ThemeMode.system` gave dark-mode devices a dark scaffold with near-black text; the dark palette itself turned out to be scraped from the prototype's phone-mockup bezel and gallery captions (colors present in zero actual screens), so it was deleted and `ThemeMode.light` pinned. Screen files were touched only by a mechanical `AppColors.lightX` → `AppColors.X` rename across 17 files. Design spec: `docs/superpowers/specs/2026-07-17-mobile-design-system-design.md`. Slices 2–6 — refactoring auth (6 screens), client core (4), client booking + jobs (7), client account + messaging (8), and worker (16) onto this foundation — are **not yet written**.
- `2026-07-18-mobile-auth-refactor.md` — IN PROGRESS. Slice 2 of 6 of the mobile screen-fidelity programme. Refactors the 8 mobile auth flow screens to consume the design system tokens and widgets, eliminating all styling debt (inline TextStyles, hex colors, and pre-existing warnings). Design spec: `docs/superpowers/specs/2026-07-18-mobile-auth-refactor-design.md`.


The remaining admin-backend sections (Dashboard, Disputes, Settings) have not been planned yet — write the next plan the same way, one subsystem at a time. A real-time/presence (WebSocket) plan remains queued as the largest remaining piece — chat is still REST/polling only. Voice/location message types remain deferred alongside OAuth sign-in, admin 2FA/JWT-revocation, and background-check integration, all explicitly deferred until after the frontend is built. On the mobile side, worker registration and a visible Sign Out UI remain unbuilt — the client auth flow is done, but there's no way yet to register as a worker or to sign out from within the app.

Known, accepted gaps carried out of the mobile design-system slice (for slices 2–6, not bugs to silently fix):
- **`AppBottomNav` has 4 tabs; the shipped shells have 5.** The widget implements the approved design's client tab bar (Home / Explore / Messages / Account), but `lib/core/router/navigation_shells.dart` renders 5 tabs for clients (adds "Post Job") and a different 5 for workers. The widget is not wired in yet, so nothing is broken — but slice 2 must decide which is right before using it. This is a product question, not a code defect.
- **`app_theme.dart`'s component themes duplicate values that `PrimaryButton`/`AppTextField` also set locally**, and the ten new widgets still don't call `Theme.of(context)`. Pick one source of truth before the screens are refactored, or the two will drift.
- **Interaction affordance is inconsistent**: `AppCard` uses `InkWell` and `SectionHeader` a `TextButton` (both get ripple and a button semantics role), while `AppFilterChip` and `AppBottomNav` use a bare `GestureDetector` (neither). Settle this for a foundation 41 screens inherit.
- **`AppTextField` has no `enabled`, `maxLines`, `focusNode`, or `textInputAction`** — Post-a-Job's description field needs multiline, so extend the widget rather than bypassing it.
- Nine tokens are defined but unused (`surfaceMuted`, `textSlate`, `infoTint`, `warningTint`, `successSurface`, `warningText`, `AppRadius.sm`, `AppRadius.lg`, `AppShadows.cardAlt`) — forward declarations for later slices.
- `Avatar`'s `imageUrl`/`errorBuilder` fallback path is implemented but untested (a widget test would need an `HttpClient` override).

## Non-Project Directories

`.remember/`, `.playwright-mcp/`, and `.superpowers/` are tooling-generated (session memory, browser-testing artifacts, and subagent-driven-development scratch — task briefs, implementer reports, review diffs, and a progress ledger — respectively). None are project source; ignore them when exploring the repository. `.remember/` and `.playwright-mcp/` are gitignored at the repo root; `.superpowers/sdd/` self-ignores via its own `.gitignore`.

`Design/*.html` are large bundled prototypes (~650KB–1MB each). Don't grep them for structure — the markup is JS-bundled, so a grep for CSS variables or screen containers returns nothing useful. Serve the folder and inspect in a browser instead (a `design-app` config already exists in `.claude/launch.json`, serving `Design/` on port 5500).
