# Architecture

ServLocal is a zero-commission local services marketplace (TaskRabbit/Thumbtack-style) for the US market. One backend is meant to serve three frontends; only two exist yet.

```
backend/   Node.js + Express + TypeScript REST API, PostgreSQL via Prisma   ← exists
mobile/    Flutter app (Android + iOS) — client + worker experience         ← exists
admin/     Next.js internal ops dashboard                                    ← not scaffolded
website/   Next.js marketing site                                            ← not scaffolded
```

`admin/` and `website/` were designed and approved (prototypes under `Design/`) but no code exists for either yet — verify with `ls` before referencing a path inside them.

> **This file describes the code as it actually is on disk (checked 2026-08-05), not the architecture narrated in the root `CLAUDE.md`.** Both the backend's user model and the mobile app's internal structure have moved on significantly since that file was last updated — see the callouts below. Treat this file, [database.md](database.md), and [security.md](security.md) as more current for those areas.

## Backend

Layering: `routes` (URL → controller) → `controllers` (HTTP request/response, inline Zod validation) → `services` (business logic reused across controllers) → `lib/prisma.ts` (one Prisma client singleton).

```
backend/src/
├── app.ts            createApp() — registers every router + the terminal error handler
├── server.ts          entrypoint, calls createApp().listen()
├── routes/            12 routers: admin, appointments, auth, bookings, categories,
│                       chat, favourites, gigs, jobPosts, offers, subscriptions,
│                       users, workers
├── controllers/        13 controllers (1:1 with routers except jobOffers.controller.ts
│                       and reviews.controller.ts, which don't have their own router —
│                       reviews are exposed through bookings/workers routes, job offers
│                       through offers.routes.ts)
├── services/           cloudinary, email, otp, password-reset, stripe, twilio
├── middleware/         auth.ts (requireAuth), adminAuth.ts (requireAdminAuth), asyncHandler.ts
├── lib/                prisma.ts, firebase.ts (Firebase Admin SDK init + ID-token verification)
├── utils/              jwt.ts (sign/verify)
└── validators/         auth.validators.ts — a legacy exception; every other controller
                        defines its Zod schemas inline at the top of the controller file
                        (e.g. `createBookingSchema` in bookings.controller.ts)
```

Every async route handler is wrapped in `asyncHandler` (see [errorhandling.md](errorhandling.md)). Tech: TypeScript (`strict: true`), Express 4, Prisma + PostgreSQL (Neon), Zod, JWT + bcrypt, Firebase Admin (phone auth) + `google-auth-library` (Google sign-in) + Twilio (legacy SMS OTP fallback), Cloudinary (uploads), Stripe (worker subscription billing only — see the "no commission" constraint below), Jest + Supertest (tests run against the real Neon DB, not mocks).

### Account model: `Client` / `Worker`, not a unified `User`

`backend/prisma/schema.prisma` has separate `Client` and `Worker` tables (see [database.md](database.md)) — there is no `User` model. A request's role (`CLIENT` / `WORKER` / `ADMIN`) is never stored on a row; it's decided at signup/login time by *which table the account was created in or found in*, then baked into the JWT's `role` claim (`backend/src/utils/jwt.ts`). `requireAuth` (`middleware/auth.ts`) just verifies the JWT signature and attaches its payload to `req.user`; nothing re-checks the DB on every request.

This has one significant consequence: **there is currently no code path that ever produces a `role: 'ADMIN'` JWT** — see [security.md](security.md#admin-role-is-currently-unreachable) for the confirmed, currently-failing test that demonstrates it.

### Auth methods

Four ways to authenticate now exist side by side (`routes/auth.routes.ts`):
- **Password** — `POST /api/auth/signup` / `/login`, bcrypt-hashed, looks up `Client` then `Worker` by email (or a specific table if `role` is passed).
- **Google Sign-In** — `POST /api/auth/google`. Verifies a native `idToken` via `google-auth-library`, or (web, since `google_sign_in_web`'s imperative flow can't reliably produce an idToken) an `accessToken` against Google's userinfo endpoint. Get-or-create by email; social-created rows get `passwordHash: ''`.
- **Firebase phone auth** — `POST /api/auth/verify-firebase-token`, verified via `lib/firebase.ts` against the Firebase Admin SDK. This is the phone-verification path the mobile app actually uses now (`mobile/lib/screens/auth/verify_phone_screen.dart` / `confirm_phone_screen.dart`).
- **Legacy Twilio SMS OTP** — `POST /api/auth/otp/send` + `/otp/verify` (aliased as `/send-otp` + `/verify-otp`), backed by the `OtpCode` table and `otp.service.ts`. Falls back to console-logging the code when `TWILIO_*` env vars are empty. Still wired but superseded by Firebase phone auth for the live mobile flow.

### Business constraints (apply across every subsystem)

- **No commission, ever** — no endpoint processes a payment between a client and a worker. The only money the platform handles is the worker's $5/month Stripe subscription.
- **US market** — phone numbers in E.164 (`+1XXXXXXXXXX`); currency always USD.
- **Cash-first UX** — booking/job flows surface "pay in cash directly to the worker" messaging.

## Mobile

Flutter, Android + iOS only (no `web/` directory — `flutter create . --platforms web` generates throwaway scaffolding if you need a browser preview; remove it and revert `.metadata` afterward).

```
mobile/lib/
├── main.dart          Firebase.initializeApp() → MultiProvider (13 ChangeNotifiers) → MaterialApp
├── routes.dart         named-route constants
├── app_routes.dart      String → WidgetBuilder route table used by MaterialApp.routes
├── theme.dart           SL.theme() / SL.darkTheme() — both light AND dark themes exist
├── firebase_options.dart
├── data/mock_data.dart  fixture data, still referenced by not-yet-live screens
├── models/models.dart   all model classes in one file
├── screens/
│   ├── auth/            splash, sign in, create account, verify/confirm phone, forgot password, preferences
│   ├── client/           ~20 screens: home, explore, categories, bookings, jobs, chat, account, settings
│   └── worker/           ~20 screens: dashboard, jobs, gigs, calendar, earnings, verification, subscription
├── services/             api_client.dart (shared HTTP client) + one service per domain: auth, booking,
│                         catalog, chat, gig, job, location, token_storage, plus mock_services.dart
├── state/app_state.dart  all 13 ChangeNotifier controllers in one 1200-line file (see below)
├── utils/                image_pick.dart, validators.dart
└── widgets/              common.dart, gig_photo_card.dart, motion.dart, nav_bars.dart,
                          sl_location_card.dart, sl_text_field.dart, status_stepper.dart
```

State management is the `provider` package (`ChangeNotifier` + `MultiProvider`), **not** Riverpod. Networking is the `http` package via a hand-rolled `ApiClient` (`services/api_client.dart`) with a static shared-token pattern (`ApiClient.setSharedToken`) — **not** `dio`. Routing is a flat `String`-keyed route table (`routes.dart` + `app_routes.dart`) — **not** `go_router`. `main.dart` registers 13 controllers: `SessionState, SignupController, BookingController, JobController, CatalogController, AddressController, WorkerProfileController, ChatController, PreferencesController, VerificationController, PaymentController, CalendarController, GigController`.

> **This supersedes the root `CLAUDE.md`'s "Mobile Design System" section**, which documents a `lib/core/theme/` + `lib/core/widgets/` token system, Riverpod (`Notifier`/`NotifierProvider`), go_router, dio, and flutter_secure_storage. None of `lib/core/`, `lib/features/`, `AppColors`, `AppSpacing`, `PrimaryButton`, `AppTextField`, etc. exist on disk anymore. The mobile app was substantially restructured after that section was written — commit history under `mobile/lib/state/` and `mobile/lib/data/` (`git log --oneline -- mobile/lib/state mobile/lib/data`) shows the rewrite. Do not point new mobile work at the old `lib/core/` conventions without first confirming they're still current; they are not, as of this writing.
>
> One concrete symptom: `CLAUDE.md` states light mode only, "There is no `AppTheme.dark`." `theme.dart` currently defines `SL.darkTheme()` and `main.dart` picks the active theme from `PreferencesController.themeMode` — dark mode has been reintroduced.

Key mobile dependencies (`pubspec.yaml`): `provider`, `http`, `firebase_core`/`firebase_auth`, `google_sign_in`, `geolocator`, `image_picker`, `cached_network_image`, `flutter_animate`, `flutter_slidable`, `confetti`. No `dio`, `riverpod`, `go_router`, or `flutter_secure_storage`.

## Non-project directories

`.remember/`, `.playwright-mcp/`, and `.superpowers/` are tooling-generated (session memory, browser-testing artifacts, subagent-driven-development scratch) — not project source. `Design/*.html` are large bundled prototypes (~650KB–1MB); serve the folder and inspect in a browser rather than grepping the markup.
