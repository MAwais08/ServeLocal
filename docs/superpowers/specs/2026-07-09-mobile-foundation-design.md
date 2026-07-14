# Mobile Foundation — Design Spec

## Context

`mobile/` does not exist yet. The full 41-screen Flutter app (client + worker experience) was designed and approved via Claude Design and lives as a standalone interactive prototype at `Design/ServLocal App (standalone).html`. The backend (`backend/`) is fully built: nine merged subsystems, 219 passing tests, REST API under `/api`.

Building "the mobile app" as one project is too large for a single spec — it spans auth, client browsing/booking, worker operations, subscriptions, chat, and the reverse-marketplace job flow, each already a separate backend subsystem. This spec covers only the **first** sub-project: **Foundation** — the scaffold every other mobile sub-project depends on. Subsequent sub-projects (Auth flow, Client experience, Worker experience, Chat, Job marketplace, Account/settings) will each get their own spec → plan → implementation cycle, following the same pattern the backend used per-subsystem.

## Goal

Stand up a runnable Flutter app with navigation, theming, and an API/session layer wired end-to-end against the real backend — provable by booting the app and seeing a successful `GET /health` call — with no real feature screens yet.

## Decisions

- **State management**: Riverpod. Compile-safe, testable, minimal boilerplate for a greenfield app.
- **Routing**: go_router. Declarative routes, built-in redirect support used for auth-gating.
- **API client**: dio + hand-written repository classes (one per backend subsystem, added in later sub-projects). dio interceptors handle attaching the JWT and reacting to 401s. No code generation — the backend doesn't publish an OpenAPI spec, so a generated client isn't worth the setup cost.
- **Token storage**: flutter_secure_storage (Keychain on iOS, Keystore on Android).
- **Project structure**: feature-first (`lib/features/<name>/`), mirroring the backend's per-subsystem organization.
- **Platforms**: Android and iOS both, from the start.
- **API base URL**: supplied via `--dart-define=API_BASE_URL=...` at run/build time. No hardcoded environment constants, no secrets committed — mirrors how `backend/.env` configures the server per-environment.
- **Design system source of truth**: `Design/ServLocal App (standalone).html`'s embedded stylesheet (Inter font family; teal `#0097A7` primary / green `#22C55E` accent seen in its custom CSS properties, full token set to be read directly from that file during implementation — same "open the prototype, don't guess" convention the backend plans already follow for copy/fields/flow). No token table is enumerated in this spec; the prototype file is authoritative.
- **Testing**: smoke-level only for Foundation (app boots, router redirect logic, secure-storage round-trip, auth-header interceptor). Feature-level testing belongs to each feature's own later spec, matching how the backend added tests per subsystem incrementally rather than all upfront.

## Structure

```
mobile/
  lib/
    core/
      theme/          # ThemeData built from the prototype's palette/typography/spacing
      api/            # dio instance + interceptors (attach Authorization header, handle 401)
      storage/         # secure-storage wrapper: read/write/clear token
      router/          # go_router config + auth-redirect logic
      widgets/         # shared primitives (buttons, inputs) styled to the theme
    features/
      auth/            # session state provider only (isLoggedIn / currentUser) — no screens yet
      splash/          # boot screen: reads stored token, redirects, calls GET /health
      home_placeholder/    # bare placeholder screen the router sends an authenticated session to
      signed_out_placeholder/  # bare placeholder screen the router sends an unauthenticated session to
  test/
```

`auth`'s *state* (not UI) and two placeholder destination screens exist in Foundation purely so the router has somewhere real to redirect to. Actual login/signup/OTP screens are the next sub-project ("Auth flow") and will replace `signed_out_placeholder`.

## Data flow

1. App boots → `splash` reads the token from secure storage.
2. dio instance is configured with the `--dart-define` base URL and, if a token exists, an `Authorization: Bearer <token>` header via interceptor.
3. Router's redirect logic checks the Riverpod auth-state: no token → `signed_out_placeholder`; token present → `home_placeholder`.
4. Independent of auth state, `splash` calls `GET /health` (unprefixed, per the backend's intentional convention) to prove the full plumbing — base URL, dio, network — works end-to-end before any real feature exists.

## Error handling

A dio interceptor watches for `401` responses on any authenticated call: it clears the stored token and flips the Riverpod auth-state, which the router reacts to by redirecting to `signed_out_placeholder`. No manual navigation calls scattered through feature code — redirects are centralized in the router's `redirect` callback, consistent with go_router's intended usage.

## Testing

- Widget test: app boots and renders `splash`.
- Unit test: router redirects to `signed_out_placeholder` when no token is stored.
- Unit test: secure-storage wrapper round-trips a token (write then read returns the same value).
- Unit test: dio interceptor attaches `Authorization: Bearer <token>` to outgoing requests when a token is present, and omits it when absent.

## Explicitly out of scope

- Login/signup/OTP screens (next sub-project: Auth flow)
- Any real feature screens (client browsing/booking, worker operations, chat, job marketplace, account/settings)
- Push notifications
- Deep linking beyond the basic auth redirect
- App icons, splash-screen branding assets
- CI/CD pipeline

## Definition of done

- `flutter run` boots the app on an emulator/simulator, hits the real local backend's `GET /health`, and lands on the correct placeholder screen based on stored-token state.
- `flutter test` passes the four smoke tests listed above.
- Folder structure matches the layout above, ready for the Auth-flow sub-project to add real screens under `features/auth/` without restructuring.
