# AGENTS.md

Guidance for any AI coding agent working in this repository.

## Read CLAUDE.md first

**[`CLAUDE.md`](CLAUDE.md) is the single source of truth** for this project: the current status of every subsystem, commands, architecture, conventions, and the full list of known-and-accepted gaps. Read it before touching code. Five deeper reference docs also live at the repo root — [architecture.md](architecture.md), [phases.md](phases.md), [database.md](database.md), [security.md](security.md), [errorhandling.md](errorhandling.md) — for when `CLAUDE.md`'s summary isn't enough detail.

This file exists so that agents which look for `AGENTS.md` by convention find their way there. It duplicates only the constraints that are expensive to violate — everything else lives in `CLAUDE.md`, and where the two ever disagree, **`CLAUDE.md` wins**.

One constraint worth surfacing here directly because it's easy to build wrong assumptions on top of: **the backend's account model is `Client`/`Worker` (separate tables), not a unified `User`, and there is currently no way to obtain a `role: 'ADMIN'` JWT through any real signup/login flow** — the Admin Backend is fully built but unreachable. See [security.md](security.md#admin-role-is-currently-unreachable).

## What ServLocal is

A zero-commission local services marketplace (TaskRabbit/Thumbtack-style) for the US market. Workers pay a flat $5/month subscription to be listed; clients pay workers **directly in cash**. The platform never touches job payments.

## Non-negotiable business rules

- **No commission, ever.** Never build an endpoint or flow that processes a payment between a client and a worker. The only money the platform handles is the worker's $5/month Stripe subscription.
- **US market.** Phone numbers are validated and stored in E.164 (`+1XXXXXXXXXX`); currency is always USD.
- **Cash-first UX.** Booking and job flows should surface "pay in cash directly to the worker" rather than hiding it.

## Repository layout

```
backend/   Node + Express + TypeScript REST API, PostgreSQL via Prisma   (exists)
mobile/    Flutter app (Android + iOS), client + worker experience       (exists)
admin/     Next.js internal ops dashboard                                (NOT created)
website/   Next.js marketing site                                        (NOT created)
Design/    Three approved standalone HTML prototypes
docs/superpowers/{specs,plans}/   Per-slice design specs and TDD plans
```

`admin/` and `website/` are designed and approved but not scaffolded. Never reference paths inside them without checking first.

## Before implementing a screen or endpoint

The UI was fully designed and approved up front. Open the relevant prototype in `Design/` and confirm the exact copy, fields, and flow rather than guessing. These are large JS-bundled HTML files — grepping them for structure returns nothing useful, so serve the folder and view it in a browser (`.claude/launch.json` has a `design-app` config on port 5500).

## Verification bars

Run these before claiming work is done, and report the real output:

| Where | Command | Expected |
| --- | --- | --- |
| `backend/` | `npm test` | Unverified — re-run and report the real number. The old "241 passing" figure predates the `Client`/`Worker` table split and is known-stale; `tests/admin.test.ts` fails at least one test today (see [security.md](security.md)). Needs `backend/.env` with a real Neon `DATABASE_URL`. |
| `mobile/` | `flutter test` | 76 passing across 15 files (confirmed 2026-08-03, no backend needed) |
| `mobile/` | `flutter analyze` | 0 issues (confirmed 2026-08-03) |

The "2 baseline `withOpacity` issues in `client_account_screens.dart`" figure from earlier versions of this file is stale — that file doesn't exist under that name anymore. 0 is the current clean baseline; re-verify before trusting it on a long-lived branch. Use `Color.withValues(alpha: …)` over `withOpacity` in new code regardless.

## Mobile: two things that are easy to get wrong

1. **Most screens exist; auth, worker gigs, and client direct-booking talk to the backend.** Most other `client/` and `worker/` screens still render from `lib/data/mock_data.dart`. A screen existing does not mean it is live-wired — check its `services/*.dart` client and its controller in `lib/state/app_state.dart` before assuming otherwise. `ApiClient` shares tokens statically via `ApiClient.setSharedToken` across all services.
2. **The design system is the `SL` class (`lib/theme.dart`) + `SL`-prefixed widgets (`lib/widgets/`), not `lib/core/`.** That older `lib/core/theme/`+`lib/core/widgets/` system (and the Riverpod/go_router/dio architecture it shipped alongside) was fully replaced — see `CLAUDE.md`'s Mobile Design System section for the current widget inventory. Screens not yet touched by a design-system pass may still contain inline `TextStyle`s and hex literals outside `SL` — expected, not a bug to fix ad hoc.

### Design-system rules

- **Dark mode exists** (`SL.darkTheme()` in `lib/theme.dart`, selected via `PreferencesController.themeMode`) — this reverses a previous "light mode only" rule in this file. Confirm current intent before assuming either light-only or full per-screen dark support is the goal.
- **Colors, radii, and shadows come from the `SL` class** (`lib/theme.dart`) — it holds every token as a `static const`, including the hex literals themselves; that's the token source, not a violation. Screen code should reference `SL.xxx`, not repeat a hex literal.
- **The primary CTA is radius 14 (`SL.rBtn`), not a pill.** `SL` also defines `rInput` (13), `rCard` (16), `rCardLg` (18).
- **Never put `minimumSize` on a global button theme.** `Size.fromHeight(h)` is `Size(double.infinity, h)` — an infinite *minimum width* that silently stretches every button which doesn't set its own size. This shipped once and stretched two compact buttons on real screens.
- **`SLTextField` (`lib/widgets/sl_text_field.dart`) wraps `TextFormField`.** Extend/reuse it rather than dropping back to a raw `TextField`/`TextFormField` in screen code — see the UI Polish Invariants below for its focus-glow behavior, which is load-bearing, not decorative.
- **UI Polish Invariants (Apply whenever polishing UI)**:
  - **Active Focus Glow**: `SLTextField` must include active `FocusNode` listeners for mint background tint (`#F4FAFA`), vivid teal border (`1.8px`), soft teal focus aura shadow (`BoxShadow(color: Color(0x220097A7), blurRadius: 12)`), and active icon tint transitions.
  - **Grouped Surface Cards**: Form inputs, OTP sections, and feature cards should be grouped inside white elevated surface cards (`BoxShadow(color: Color(0x0C082C34), blurRadius: 16)`) rather than flat scaffold layouts.
  - **Active OTP Highlights**: OTP boxes (`SLOtpField`) must feature focus state animations with mint tint, vivid teal border, and soft glow shadow.
  - **No Inline Error Subtext**: Do not display red error subtext labels under input fields anywhere in the app. Use pop-up messages (snackbars) for validation feedback and highlight input field border lines in red when invalid.
  - **Gig Card Hero Photo Ratio**: `SLGigPhotoCard` uses a 160px height 16:9 hero photo container (`BoxFit.cover`, 14px radius). Recommended image upload resolution for gigs is 1280 × 720 px (16:9 ratio, max 5MB PNG/JPG/WEBP).
  - **Mobile Wizard Form Layouts**: Multi-step forms (`CreateGigScreen`) must use single-step focused views, top segment progress bar, 2-column visual category grids, `Wrap(spacing: 8, runSpacing: 8)` for multi-option chip selectors (preventing text wrapping without scrolling), fixed bottom dock (`Back` + `"Next Step →"`), and a live `SLGigPhotoCard` marketplace preview box on the final step.

### Backend & API Rules

- **Flexible Multipart Uploads**: All file upload endpoints (e.g., `/users/me/avatar`) must accept both `file` and `avatar` field names via `upload.fields([{ name: 'file' }, { name: 'avatar' }])` to prevent `MulterError: Unexpected field (LIMIT_UNEXPECTED_FILE)` across different API client implementations.
- **Cross-Platform Location Handling**: Use `geolocator` with `LocationAccuracy.high` and OpenStreetMap Nominatim for exact GPS reverse geocoding, with a fallback to `https://ipwho.is/` (CORS-friendly) if GPS permissions are denied.
- **Always Persist & Fetch Real Database Data (No Mock Data for Job Posts)**: All job posting, offer handling, and job board features must write to and read directly from the PostgreSQL Prisma database via backend REST API endpoints. Never use fake or local mock data fallbacks for job posts so that client-posted jobs safely persist in the database and appear immediately on the worker (pro) side.

## How work is planned here

Each subsystem slice gets a design spec in `docs/superpowers/specs/` and a TDD, task-by-task plan in `docs/superpowers/plans/`, executed one task at a time. Follow that pattern for substantial new work rather than implementing large changes ad hoc. `CLAUDE.md` lists every plan and its status.

Known gaps are **tracked deliberately** in `CLAUDE.md`, not oversights. Read that list before "fixing" something that looks broken — it is often a documented, accepted trade-off (several are narrow TOCTOU races and auth-staleness risks that were consciously accepted).
