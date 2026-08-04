# Gig & Booking Screens — Visual Refresh Design

## Overview

A visual/interaction upgrade to the four screens that make up ServLocal's core discovery-and-booking loop: client **Explore Gigs** and **My Bookings**, worker **My Gigs** and **Bookings**. All four are already fully wired to the live backend (see verification below) — this is presentational and interaction work only, no new endpoints, no data-model changes, no business-logic changes.

Trigger: the current screens are functionally complete but visually plain — flat lists, no motion, minimal feedback on interaction. The goal is to bring them up to the standard of a modern, "alive" mobile marketplace app (staggered entrance animation, press feedback, skeleton loading, swipe actions, a booking-status stepper) while staying inside the existing `SL.*` "Teal Canvas" design system rather than introducing a second one.

## Context worth knowing before implementing

**`CLAUDE.md`'s mobile-architecture section is stale.** It describes `lib/core/theme/`, `lib/core/widgets/`, `lib/features/`, Riverpod, and dio. None of that exists. A commit on 2026-07-24 ("ok") replaced it wholesale with the current, simpler structure: `lib/theme.dart` (the `SL` abstract class — colors, type, radii, shadows), `lib/widgets/common.dart` (the `SL*` widget library), `provider` for state, `http` for networking. **This spec targets the current structure, not what `CLAUDE.md` describes.** Re-verified baselines as of 2026-08-03: `flutter analyze` → 0 issues; `flutter test` → 55 passing, spread across 15 files under `mobile/test/` (mirroring `lib/`'s structure — `test/screens/`, `test/state/`, `test/services/`, etc.), not one monolithic file.

**Backend verification (requested alongside this design): confirmed complete.** All 7 `/api/gigs` endpoints and all 9 `/api/bookings` endpoints exist and fully cover: browsing/searching gigs, a client's own bookings with status filtering, a worker's own gigs list, and a worker's own bookings/jobs with status filtering. No missing endpoints for any of the four flows.

**Two pieces of uncommitted work in the working tree, relevant to this spec:**
1. `mobile/lib/screens/worker/worker_jobs_screen.dart` has an uncommitted, good visual redesign (header earnings chip, animated tab buttons with count badges, restructured cards with icon-row detail boxes, icon+label action buttons). This spec **builds on top of it** rather than replacing it.
2. `mobile/lib/screens/worker/create_gig_screen.dart` has an uncommitted diff that added good new validation (mandatory photo, stricter checklist-item validation, form-key validation, category icons) but **broke persistence** — `_save()` no longer calls `GigController.createGig`/`updateGig`; it fakes a delay and writes to local mock data only. Section 6 below is a small, separate fix for this, bundled into this same effort since it sits on the path from My Gigs.

## Non-negotiable constraints

- Light mode only, `SL.*` tokens only — no new hex literals, no dark-mode variant.
- No changes to booking/gig business logic, API contracts, or the Prisma schema. Every enhancement here wraps existing, already-correct data flow.
- `flutter analyze` must stay at 0 issues; `flutter test` must stay green, with new tests added for the two new shared widgets.
- Every animation must be skippable/instant-safe — respect `MediaQuery.disableAnimations` (Flutter's reduced-motion accessibility flag) by having new widgets check it and drop to no-animation instantly rather than force motion on users who've asked their OS to reduce it.

## 1. Visual language (validated interactively with the user before writing this spec)

Two card archetypes, chosen per content type rather than one style forced everywhere:

- **Gig listings** (Explore Gigs, My Gigs) → **Photo Hero**: photo banner (~120px) with a category chip and a trailing control (favorite heart for the client view, active/paused toggle for the worker view) overlaid on the photo, then a worker/stats row, title, and a price + primary-action row.
- **Bookings** (My Bookings, Worker Bookings) → **compact info-row card plus a status stepper**: Requested → Confirmed → In Progress → Done, with a pulsing dot on the active stage. Worker Bookings already has this card structure in its uncommitted redesign (extend it); My Bookings (client) does not yet — it needs the same compact info-row pattern applied from scratch, matching Worker Bookings' shape so the two feel like one family.

Cross-cutting motion, applied via `flutter_animate` rather than hand-rolled `AnimationController`s:
- List cards fade + rise in on load, staggered (~130ms delay per item), not all at once.
- Press-scale feedback (`scale 0.95-0.97`) on every tappable card/button.
- Skeleton shimmer (reuse the existing hand-rolled `SLSkeletonCard` — do not add a shimmer package, it would duplicate what's already there) while a controller's `isLoading` is true, instead of the current blank gap/spinner.
- Haptic feedback (`HapticFeedback.lightImpact()`, built into Flutter — no package) on accept/decline/complete/favorite/toggle.
- Pull-to-refresh (`RefreshIndicator`, built-in) on all four list screens.

## 2. New dependencies

Add via `flutter pub add <name>` (let pub resolve current compatible versions rather than hand-pinning numbers here):

| Package | Why |
|---|---|
| `flutter_animate` | Declarative entrance/stagger/press animations — replaces what would otherwise be several hand-rolled `AnimationController`s. |
| `cached_network_image` | Fade-in + on-device caching for gig/worker photos, replacing raw `Image.network`. |
| `flutter_slidable` | Swipe-to-reveal actions on booking cards (Cancel / Message shortcuts). |
| `confetti` *(optional — cut if it feels like too much)* | A brief celebratory burst the first time a job's stepper reaches "Done." |

Deliberately **not** adding: a second animation library, a shimmer package (redundant with the existing hand-rolled `SLSkeleton`), or any state-management/networking replacement (out of scope — `provider`/`http` stay as-is).

## 3. New shared widgets (`mobile/lib/widgets/`)

### `SLStatusStepper` (new file `widgets/status_stepper.dart`)

```dart
/// Horizontal 4-stage booking-lifecycle tracker: Requested / Confirmed /
/// In Progress / Done. Only meaningful for bookings on the normal happy
/// path — callers must NOT render this for a declined or cancelled
/// booking (see per-screen notes below); those keep their existing
/// SLStatusBadge-only treatment.
class SLStatusStepper extends StatelessWidget {
  const SLStatusStepper({super.key, required this.currentStage});

  /// 0 = Requested, 1 = Confirmed, 2 = In Progress, 3 = Done.
  final int currentStage;

  @override
  Widget build(BuildContext context) { ... }
}
```

Stage-mapping guidance for callers (both booking screens need this):
- `pending` → 0. `confirmed` → 1. `proposed` (reschedule proposed on an already-accepted booking) → 1, with the existing `SLStatusBadge.proposed()` shown alongside for the reschedule nuance — the stepper itself doesn't need a 5th stage for this. `awaitingClientReview` → 3 (the work is physically done; review is separate). A `past` booking that completed normally → 3.
- **"In Progress" (stage 2) has no backing status in the current data model** — `BookingStatus` jumps straight from `confirmed` to `awaitingClientReview`/`past`, with nothing tracking "the worker has arrived and started." Rather than add a new backend status (out of scope — no business-logic changes), derive it client-side, display-only: a `confirmed` booking whose scheduled date/time has already passed (compare against the current time using the booking's existing date/time fields) renders as stage 2 instead of stage 1. This is purely a rendering choice, not a stored state, and can be revisited if a real "in progress" signal is ever added to the backend.
- A `past` booking that was **cancelled** → do not render the stepper at all; keep the current badge-only card treatment. The `past` bucket mixes completed and cancelled bookings (per the existing "surface cancelled bookings in Past instead of dropping them" behavior) — whichever field the current Past-tab rendering already uses to tell them apart is the one to branch on here; this is a display-only branch, not a new query.

### `SLGigPhotoCard` (new file `widgets/gig_photo_card.dart`)

```dart
/// Photo-hero card shared by gig-browsing (client Explore Gigs) and
/// gig-management (worker My Gigs) lists.
class SLGigPhotoCard extends StatelessWidget {
  const SLGigPhotoCard({
    super.key,
    this.photoUrl, // nullable: falls back to the existing SLPhotoPlaceholder
                    // for gigs created before photos were mandatory
    required this.categoryLabel,
    required this.title,
    required this.priceLabel,
    required this.primaryActionLabel,
    this.onPrimaryAction,
    this.onTap,
    this.trailingPhotoControl, // favorite heart (client) or active/paused toggle (worker)
    this.subtitleRow,          // worker avatar+name+rating (client) or stats row (worker)
  });
  ...
}
```

Both widgets get unit/widget tests under `mobile/test/`.

## 4. Per-screen specifics

### Explore Gigs — `mobile/lib/screens/client/explore_screen.dart`
- Gig cards → `SLGigPhotoCard` with a favorite-heart trailing control and staggered entrance.
- Skeleton cards (`SLSkeletonCard`, already exists) while `GigController.loadBrowseGigs()` is in flight, replacing the current blank gap.
- Filter chips animate their selected state (color/border transition) instead of snapping.
- Pull-to-refresh.
- Clean up the inline hex `Color(0x...)` literals already in this file (flagged during investigation) onto `SL.*` tokens while touching these sections.

### My Bookings — `mobile/lib/screens/client/my_bookings_screen.dart` (the shared `MyBookingsList` the Explore tab embeds)
- Booking cards gain `SLStatusStepper` per the mapping above.
- `flutter_slidable`: swipe a pending card to reveal Cancel; swipe a confirmed card to reveal Message.
- Upcoming/Past tabs and the status-filter chips get animated transitions.
- Empty states (`SLEmptyState`, already exists) get a subtle icon bounce-in.

### My Gigs (worker) — `mobile/lib/screens/worker/services_pricing_screen.dart`
- Gig cards → `SLGigPhotoCard` with an active/paused toggle trailing control and a stats row (views / bookings / rating) sourced from the existing gig fields.
- Staggered entrance; skeleton cards while `GigController.loadMyGigs()` is in flight.
- "Booking Requests" tab badge pulses when there's a new/unread request.

### Bookings (worker jobs) — `mobile/lib/screens/worker/worker_jobs_screen.dart`
- Keep the existing uncommitted redesign as the base. Add: `SLStatusStepper` on cards, staggered entrance, `flutter_slidable` swipe-to-message on confirmed job cards, animated count-up on the "$X Earned" header chip, and (optional) the confetti burst triggered once per completion action taken in the current session (e.g. right after `controller.select(b)` + the complete-job flow returns) — not on every rebuild/list reload, which would re-fire it every time the Completed tab is revisited.

## 5. Testing plan

- New widget tests for `SLStatusStepper` (all 4 stages render correctly; a cancelled/declined booking renders no stepper) and `SLGigPhotoCard` (both trailing-control variants).
- `flutter analyze` stays at 0 issues; `flutter test` stays green.
- Manual pass: run via the existing `mobile-web` launch config, click through all four screens (including empty/loading/error states where feasible), screenshot before calling the work done — not relying on the automated suite alone for visual correctness.

## 6. Separate small fix: `create_gig_screen.dart` persistence bug

Restore the real API calls in `_save()`:

```dart
// Currently (uncommitted, broken): fakes Future.delayed(600ms), mutates
// _existingGig fields directly or inserts into MockData.mockGigs — never
// touches the backend.
//
// Restore to: call context.read<GigController>().createGig(...) /
// .updateGig(...) inside a try/catch, surfacing a failure snackbar on
// error (matching the pattern the committed version had before this
// diff), while KEEPING the new validation added in the uncommitted diff
// (mandatory photo, stricter checklist-item length check, form-key
// validation) and the new category icons.
```

## Out of scope (deferred, not forgotten)

- `worker_gig_details_screen.dart` (single-gig detail/analytics) and the booking detail screens — will look slightly plainer next to these redesigned lists at first; worth a follow-up pass once this lands.
- Any change to booking/gig backend logic, the Prisma schema, or API contracts.
- Dark mode (out of scope for the whole app per existing project convention).
