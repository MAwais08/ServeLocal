# AGENTS.md

Guidance for any AI coding agent working in this repository.

## Read CLAUDE.md first

**[`CLAUDE.md`](CLAUDE.md) is the single source of truth** for this project: the current status of every subsystem, commands, architecture, conventions, and the full list of known-and-accepted gaps. Read it before touching code.

This file exists so that agents which look for `AGENTS.md` by convention find their way there. It duplicates only the constraints that are expensive to violate — everything else lives in `CLAUDE.md`, and where the two ever disagree, **`CLAUDE.md` wins**.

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
| `backend/` | `npm test` | 241 passing (hits a real Neon database — needs `backend/.env`) |
| `mobile/` | `flutter test` | 45 passing (no backend needed) |
| `mobile/` | `flutter analyze` | **exactly 2** baseline issues (or 0 errors) |

Those 2 Flutter issues are pre-existing `withOpacity` deprecation infos in `client_account_screens.dart`, deliberately left for the per-screen refactor slices. Treat 2 as the baseline: a higher number means the change introduced something new. Use `Color.withValues(alpha: …)` in new code.

## Mobile: two things that are easy to get wrong

1. **All 41 screens exist; `auth/` and `worker gigs/` talk to the backend.** Every other `client/` and `worker/` screen renders from `lib/core/api/dummy_data.dart`. A screen existing does not mean it is live-wired. `ApiClient` shares tokens statically via `ApiClient.setSharedToken` across all services (`GigService`, `AuthService`, etc.). Additionally, `authRepositoryProvider` was previously forced to dummy mode (commit `92fdcb7`) for offline testing — keep API token propagation intact.
2. **The design system exists, and `auth/` + `gigs/` have been fully refactored and integrated onto it.** `lib/core/theme/` and `lib/core/widgets/` are slice 1; slice 2 (auth refactor) and Worker Gig management are merged. Slices 3–6 (client core, client booking + jobs, client account + messaging, worker screens) are unwritten. Non-auth screen files therefore still contain inline `TextStyle`s and hex literals — expected, not a bug to fix ad hoc.

### Design-system rules

- **Light mode only.** The approved design has no dark mode. There is no `AppTheme.dark` and no `AppColors.dark*`; `main.dart` pins `themeMode: ThemeMode.light`. A previous dark theme was reverse-engineered from the prototype's phone-mockup bezel and shipped an unreadable UI — do not recreate one without designing it first.
- **No hex literals in `lib/core/widgets/`.** Every color, size, radius, and shadow comes from the token files in `lib/core/theme/`.
- **The primary CTA is radius 14 (`AppRadius.card`), not a pill.** `AppRadius.pill` (99) is for badges, chips, and avatars only.
- **Never put `minimumSize` on a global button theme.** `Size.fromHeight(h)` is `Size(double.infinity, h)` — an infinite *minimum width* that silently stretches every button which doesn't set its own size. This shipped once and stretched two compact buttons on real screens.
- **`AppTextField` / `SLTextField` wraps `TextFormField`.** It supports `validator`, `maxLines`, `enabled`, `focusNode`, `textInputAction`, and `onFieldSubmitted`. Extend it rather than dropping back to a raw `TextField` or `TextFormField` in screen code.
- **UI Polish Invariants (Apply whenever polishing UI)**:
  - **Active Focus Glow**: `SLTextField` must include active `FocusNode` listeners for mint background tint (`#F4FAFA`), vivid teal border (`1.8px`), soft teal focus aura shadow (`BoxShadow(color: Color(0x220097A7), blurRadius: 12)`), and active icon tint transitions.
  - **Grouped Surface Cards**: Form inputs, OTP sections, and feature cards should be grouped inside white elevated surface cards (`BoxShadow(color: Color(0x0C082C34), blurRadius: 16)`) rather than flat scaffold layouts.
  - **Active OTP Highlights**: OTP boxes (`SLOtpField`) must feature focus state animations with mint tint, vivid teal border, and soft glow shadow.
  - **No Inline Error Subtext**: Do not display red error subtext labels under input fields anywhere in the app. Use pop-up messages (snackbars) for validation feedback and highlight input field border lines in red when invalid.

### Backend & API Rules

- **Flexible Multipart Uploads**: All file upload endpoints (e.g., `/users/me/avatar`) must accept both `file` and `avatar` field names via `upload.fields([{ name: 'file' }, { name: 'avatar' }])` to prevent `MulterError: Unexpected field (LIMIT_UNEXPECTED_FILE)` across different API client implementations.
- **Cross-Platform Location Handling**: Use `geolocator` with `LocationAccuracy.high` and OpenStreetMap Nominatim for exact GPS reverse geocoding, with a fallback to `https://ipwho.is/` (CORS-friendly) if GPS permissions are denied.
- **Always Persist & Fetch Real Database Data (No Mock Data for Job Posts)**: All job posting, offer handling, and job board features must write to and read directly from the PostgreSQL Prisma database via backend REST API endpoints. Never use fake or local mock data fallbacks for job posts so that client-posted jobs safely persist in the database and appear immediately on the worker (pro) side.

## How work is planned here

Each subsystem slice gets a design spec in `docs/superpowers/specs/` and a TDD, task-by-task plan in `docs/superpowers/plans/`, executed one task at a time. Follow that pattern for substantial new work rather than implementing large changes ad hoc. `CLAUDE.md` lists every plan and its status.

Known gaps are **tracked deliberately** in `CLAUDE.md`, not oversights. Read that list before "fixing" something that looks broken — it is often a documented, accepted trade-off (several are narrow TOCTOU races and auth-staleness risks that were consciously accepted).
