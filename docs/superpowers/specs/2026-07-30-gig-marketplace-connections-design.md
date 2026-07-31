# Gig ↔ Job-Post Marketplace: Connection Fixes

## Overview

Following a full wiring audit of the client and worker mobile screens (gig creation, discovery, booking, completion, reviews, chat, profiles), this spec consolidates the app's discovery model to the two paths the product actually wants and fixes every broken or half-wired connection the audit found. No backend work is in scope — this is entirely mobile-side UI/state wiring, consistent with the rest of the app's current mock-data-driven screens.

**The two discovery paths, as decided:**
- **Gigs**: a worker creates a gig listing; a client browses and books it. Booking is not a separate third path — it's simply how a client engages a gig.
- **Job posts**: a client posts a job; workers browse the job board and send offers. (Already built — `post_job_screen.dart` → `job_board_screen.dart` → `send_offer_screen.dart` → `job_offers_screen.dart` → appointment → booking. Out of scope for this pass except where it intersects the fixes below.)

**Relationship to `docs/superpowers/specs/2026-07-29-client-navigation-redesign.md`:** that earlier spec's 5-tab `ClientNavBar` (Home / Explore / My Jobs / Chats / Account) is already implemented and unchanged by this spec — its Task 1 matches the current `nav_bars.dart` verbatim. That spec's Explore tab already intended "Direct Bookings" to be an "Integrated `my_bookings_screen.dart` view" — but the version that actually got built is a separate, bespoke booking-list implementation inside `explore_screen.dart` (`BookingController` + `MockData.pastBookings`), not a true embed. Section A below is a continuation of that original intent, not a break from it — it also renames the browsing tab from "Explore Pros" to "Browse Gigs," reflecting the gigs-first direction decided in this session.

## A. Discovery model consolidation

**Explore becomes a 2-tab screen: "Browse Gigs" and "My Bookings"**, replacing the current "Service Gigs" / "Direct Bookings" tabs (`explore_screen.dart:260-330`).
- "Browse Gigs" keeps its current content (the `_GigCard` grid reading `MockData.mockGigs`), now also respecting a category filter (see below).
- "My Bookings" stops rendering `explore_screen.dart`'s own separate booking-list code and instead embeds the real `MyBookingsScreen` widget directly (`mobile/lib/screens/client/my_bookings_screen.dart`) as the tab body — one source of truth, no parallel implementation. This gives gig-bookings the same always-visible placement that job-posts already get via the "My Jobs" bottom-nav tab (`nav_bars.dart:22`), fixing the asymmetry the user flagged. `account_screen.dart`'s existing "Past Orders" row (`account_screen.dart:177`) and active-booking card (`:132`) keep working unchanged — they already just push `Routes.myBookings`.

**`pro_profile_screen.dart` shows a worker's real gigs.** The hardcoded 3-row "Services & pricing" section (`pro_profile_screen.dart:98-114`) is replaced with the worker's actual `ServiceGig` entries (filtered from `MockData.mockGigs` by `workerId`), each rendered as a compact row with its own "Book" action — no more single generic profile-level "Book Now" button (`:284-285`) covering an unspecified service. Tapping a gig row here uses the same gig-detail view as Explore (see B).

**Category taps filter Explore for real.** `categories_screen.dart:129` currently does `Navigator.pushNamed(context, Routes.explore)` for every row, ignoring which category was tapped. It will instead pass `arguments: {'category': category.label}`, and `ExploreScreen` will read that argument (if present) to pre-select its category filter and open directly on "Browse Gigs".

**"View Full Worker Profile" seeds the correct controller.** `explore_screen.dart:1710-1727` currently calls `BookingController.startFor(...)`, but `ProProfileScreen` reads from `CatalogController.viewing` (`pro_profile_screen.dart:17`). Fix: call `context.read<CatalogController>().view(pro)` (matching `CatalogController.view(Pro pro)`, `app_state.dart:173-176`) before navigating, using a `Pro` constructed from the gig's own `workerName`/`workerRating`/etc. fields.

**Browsing one worker's other gigs**: since a client now reaches a worker's gig list via their profile (previous bullet), a dedicated "view all gigs" link is no longer a separate feature to build — it's the profile screen itself. No additional filter UI needed in Explore.

## B. Gig lifecycle

**New gigs persist for real.** `create_gig_screen.dart:113-131`'s `_save()` currently only `Navigator.pop`s the new `ServiceGig`; the sole caller, `services_pricing_screen.dart:34,178-181`, inserts it into `_myGigs`, a local `List.from(MockData.mockGigs)` shallow copy — never the shared list `explore_screen.dart:69` actually reads. Fix: add `MockData.mockGigs.insert(0, gig)` (a plain mutable static list append) at the point of creation, so `explore_screen.dart` and `pro_profile_screen.dart` (per section A) see it immediately, in the same running session. Editing an existing gig already works today (mutates the shared object in place) and needs no change.

**Gigs get a photo.** Add `List<Uint8List> photos` to `ServiceGig` (`models.dart:266-304`, mirroring `BookingDraft.photos`/`JobDraft.photos`'s existing pattern) and a photo-picker section to `create_gig_screen.dart`, using the same `utils/image_pick.dart` helper every other creation screen already uses. Display the first photo (or a placeholder if empty) on `_GigCard` and both gig-detail views.

**Gig detail views read real fields, not fabricated ones.** `worker_gig_details_screen.dart:64-66`'s "Clicks/Views, Bookings, Cash Earnings" stat tiles currently apply a hardcoded multiplier instead of reading the gig's own `viewsCount`/`bookingsCount` fields (`models.dart:283-284`, which already exist with defaults `142`/`28` — the multiplier was computing a fake number when a real one was sitting right there unused). Read those fields directly. The two hardcoded review cards (`:289-303`) are removed; if `pro_profile_screen.dart`'s reviews list (section D) has entries for this gig's worker, show up to 2 of those instead — otherwise show nothing rather than fake names.

**Both gig-detail UIs stay separate but share data correctly.** The worker's edit-oriented `WorkerGigDetailsScreen` and the client-facing bottom sheet in `explore_screen.dart` serve genuinely different audiences (owner-with-analytics vs. browsing-with-book-button) and both already read the same `ServiceGig` object — no merge needed, just the field-accuracy fix above.

## C. Booking lifecycle

**Client-side Cancel becomes real; client-side Reschedule is removed** (per your decision). Add `void cancel(Booking b)` to `BookingController` (`app_state.dart:212`, alongside the existing `accept`/`decline`/`propose`), setting `b.status = BookingStatus.declined` — reusing the existing enum value rather than adding a new one, since `Booking.fromJson` (`models.dart:130-133`) already treats a backend `'CANCELLED'` status as `declined` locally, and functionally both mean "this booking didn't happen." `booking_detail_screen.dart:221-245`'s cancel-confirm dialog calls this new method instead of just showing a snackbar. The `'Reschedule'` button (`booking_detail_screen.dart:169`) is deleted outright — only the worker's propose/accept/decline reschedule flow (already fully working) remains.

**Declined bookings get a real place to show up.** `my_bookings_screen.dart`'s `upcoming`/`past` getters both exclude `BookingStatus.declined` today, so a declined (or now, cancelled) booking vanishes. Add it to the "Past" tab list with a `_statusBadge()` "Cancelled" label (the badge case already exists at `my_bookings_screen.dart:286-292`, just unreachable).

**Worker's job screens read real booking state.**
- `worker_job_detail_screen.dart` currently takes no arguments and shows hardcoded content regardless of which job was tapped. `worker_jobs_screen.dart`'s cards will pass the actual `Booking` as a route argument, and the detail screen will read and display it.
- `worker_jobs_screen.dart`'s "Completed" tab (`:261-309`) currently renders only `MockData.completedJobs`. It will render `controller.bookings.where((b) => b.status == BookingStatus.past)` instead (see the new `awaitingClientReview` status in section D — a job the worker has completed but the client hasn't reviewed yet should appear in this tab too, clearly labeled, since from the worker's point of view they're done).
- `worker_dashboard_screen.dart`'s "Today's jobs" (`:66-80`) reads `controller.confirmed` (or a same-day-filtered subset if a date field is available) instead of two hardcoded cards. The card with no `onTap` gets one, matching its sibling.
- `calendar_screen.dart` marks days with an existing `Booking.dateLabel` among `controller.confirmed`/`controller.upcoming` as "scheduled," instead of a static hardcoded list. The separate "block a date" availability feature is unrelated and untouched.

## D. Completion & reviews

**New booking status: `awaitingClientReview`**, inserted in the flow between `confirmed` and `past`:

```
confirmed → (worker completes + reviews client) → awaitingClientReview → (client reviews) → past
```

- Add `awaitingClientReview` to `BookingStatus` (`models.dart:85`).
- Add to `Booking` (`models.dart:105-187`): `bool workerReviewed = false`, `int? workerRatingOfClient`, `String? workerReviewNote`, `double? cashReceived` — the fields `complete_job_screen.dart` already collects in local widget state today and currently discards.
- `complete_job_screen.dart` gains a `BookingController`/`Booking` argument (passed from wherever it's opened — currently only `worker_job_detail_screen.dart:159`, which per section C now knows which booking it's showing) and a new `BookingController.workerComplete(Booking b, {required double cashReceived, required int rating, required String note})` method: sets `cashReceived`/`workerRatingOfClient`/`workerReviewNote`/`workerReviewed = true`, moves `status` to `awaitingClientReview`.
- Client's "Complete & Review" prompt (currently shown once a booking is `confirmed`, e.g. `my_bookings_screen.dart:200`) instead appears once `status == awaitingClientReview` — a confirmed-but-not-yet-worker-completed booking shows no completion prompt on the client side at all, matching "worker marks complete" as the first step.
- `review_screen.dart`'s `completeAndReview()` call (`app_state.dart:305-309`) now runs only from an `awaitingClientReview` booking and moves it to `past` (unchanged otherwise).
- **Worker-side review-of-client screen**: a new screen mirroring `review_screen.dart`'s UI (star rating + highlight chips + free-text note, all already collected once inside `complete_job_screen.dart` — this is that same content, just persisted instead of discarded, so no new screen is actually needed here beyond wiring `complete_job_screen.dart` itself to the controller method above). This keeps the mobile app consistent with the backend, which already supports either party reviewing the other (`docs/superpowers/plans/2026-07-05-worker-operations-reviews.md`, `backend/src/controllers/reviews.controller.ts`) — no backend call is added in this pass, but the local data model now has a place for the worker's review to live, matching the shape the backend already expects (`authorId`/`targetId`-style, generic to either direction).

**Reviews get scoped per worker.** Add `String workerName` to the `Review` class (wherever it's defined — likely alongside `MockData.reviews` in `mock_data.dart`) and tag the 6 existing seed reviews across 2-3 existing mock workers (reusing existing content, not authoring new copy). `ReviewsScreen` (`reviews_screen.dart`) takes a `workerName` argument (from `pro_profile_screen.dart:130` and `worker_profile_screen.dart:126-127`, both of which already know which worker they're showing) and filters `MockData.reviews` by it, computing the average/count from that filtered list. `Pro.reviews` / `ServiceGig.reviewCount` display values are computed from this same filtered count rather than defaulting to the model's hardcoded `127` (`models.dart:280`) — a worker with 3 tagged reviews shows "3", not "127".

## E. Chat context

**Every chat entry point passes the real partner.** All ~12 `Navigator.pushNamed(context, Routes.chat)` call sites (worker profile, booking detail, incoming request, job offers, messages inbox rows, etc. — full list in the audit) change to pass `arguments: {'partner': partnerName}`, and `ChatScreen` reads it and calls `context.read<ChatController>().open(partner)` (`app_state.dart:537-540`, which already exists and already does exactly this — it's simply never called today) instead of using the hardcoded `_threadKey`/`partnerName` constants (`chat_screen.dart:29,97`).

Since `ChatController._threads` is seeded with only one real conversation (`'Marcus Johnson'`, `app_state.dart:532`), opening any other partner will correctly show an empty, fresh thread rather than an error — that's expected mock-data behavior, not a bug to fix here; a real inbox will populate once chat has a backend.

## F. Profile honesty

**Verification badges reflect real status.** `pro_profile_screen.dart:67-76`'s four badges (Verified / BG Checked / Licensed / Insured) are unconditional `const` widgets today. They'll render only when the viewed worker's `VerificationController.status == VerificationStatus.verified` (`app_state.dart:674,682`) — for this pass, since `VerificationController` is a single app-wide controller (not yet keyed per-worker in this mock-data setup), gate all four badges together on that one status rather than inventing a per-worker verification field that doesn't exist yet.

## Error handling

All of the above are local, synchronous state mutations on existing `ChangeNotifier`s (`BookingController`, `ChatController`, `CatalogController`) — consistent with how every sibling method (`accept`, `decline`, `propose`) already works, with no network calls and therefore no new error paths to handle. `MockData.mockGigs.insert(...)` and the review/verification lookups are plain in-memory operations; a lookup that finds nothing (e.g., a worker with zero tagged reviews) renders an empty/zero state rather than an error, matching how the rest of this mock-data-driven app already behaves.

## Testing

- Widget tests for the new `BookingController` methods (`cancel`, `workerComplete`) verifying the exact status transitions described above, following the existing lightweight `flutter_test` style already used in `mobile/test/state/session_state_test.dart` (plain objects, no mocking library).
- Widget test confirming `MockData.mockGigs.insert(...)` makes a newly created gig appear in `ExploreScreen`'s gig list within the same session.
- Widget test confirming `ChatController.open(partner)` changes `activeThread`, and that a `ChatScreen` opened with a given partner argument shows that partner's (possibly empty) thread.
- No automated test for the pure-UI wiring fixes (category-tap filtering, badge conditionals, gig photo display) — verified manually per this project's existing convention for screens without a mocking layer for `HttpClient`/navigation-heavy widgets.
- Manual end-to-end pass: create a gig as a worker → see it in Explore as a client → book it → accept as worker → complete as worker → confirm the client's "Complete & Review" prompt now appears → client reviews → confirm booking reaches Past → confirm chat opened from 3-4 different entry points shows the correct (if empty) partner thread each time.

## Out of scope

- Any real backend integration for gigs, bookings, chat, or reviews — this pass is UI/state wiring only, matching the existing mock-data architecture. (Noted in passing: `BookingService.submit()`/`cancelBooking()` already attempt real API calls while `accept`/`decline`/`propose`/the new `cancel` do not — this inconsistency predates this spec and isn't resolved here; it's a natural item for the eventual "connect mobile bookings to the live backend" effort.)
- The job-posts path itself (post job → job board → offers → appointment) — already built, untouched except where Explore's category-argument passing might one day extend to it (not needed for this pass).
- Renaming `booking_detail_screen.dart`/`booking_details_screen.dart` for clarity — a real but low-value naming-hygiene fix with wider blast radius (route constants, imports) than its benefit justifies right now.
- A shared reusable Pro/Gig card widget to replace the four bespoke ones (`_GigCard`, `_FavCard`, the two Home carousel cards) — flagged in the audit as a real inconsistency, but consolidating it is a larger refactor than this pass's connection-focused scope; worth its own pass later.
- Per-worker `VerificationController` state (today it's one global controller) — badges gate on the single existing status for now, per section F.
