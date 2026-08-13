# Phase 2 — Wire Fake Screens to the Existing Real Backend: Design

**Status:** Approved 2026-08-13. Supersedes the 3-day-old roadmap's 6-item Phase 2 list where they disagree (see Audit Findings below).

## Background

The `project-flow-professionalization-roadmap` (2026-08-10) named Phase 2 as "wire fake screens to existing real backend": messages inbox, worker verification, subscription/payment, categories browse, reviews list, and rating/review display everywhere. That list was written from a quick pass, before Phase 1 shipped. Before scoping an implementation plan, a 6-agent parallel audit (5 area investigations + 1 synthesis) re-verified the actual current state of every candidate screen against live code.

## Audit Findings (2026-08-13)

**The service layer is further along than assumed.** `CatalogService` (worker search, favourites, pro profile), `ReviewService.getWorkerReviews`, and `ChatService.getConversations()` are already written, correct, and called by nothing. Most of this phase is *controller* work, not *service* work.

**3 live bugs exist on `main` today, unrelated to "wiring" but will defeat it if left in place:**
1. `Pro.fromJson` (`mobile/lib/data/mock_data.dart:41-43`) reads `json['rating']`; the backend sends `avgRating`. Every API-sourced `Pro` silently shows a hardcoded `5.0`.
2. `CatalogService.fetchProsFromApi` (`mobile/lib/services/catalog_service.dart:26-27`) only accepts a bare `List` response, but `GET /api/workers/search` returns `{ workers: [...], page, limit }` — the live-fetch path silently no-ops back to mock data.
3. `messages_screen.dart:216` still passes `{'partner': thread.name}` to `Routes.chat`, while `chat_screen.dart` (rewritten in Phase 1) reads `{otherUserId, partnerName, partnerTrade}`. Tapping any inbox thread today opens an empty "conversation unavailable" state.

**Scope corrections from the original roadmap:**
- "Subscription/payment" was one item; it's actually three with very different costs (status/invoices/cancel — ready now; real Stripe checkout — needs a webview dependency the app doesn't have; update-payment-method — no sane backend shape exists for this Stripe integration at all). Deferred in full (see Non-Goals).
- Worker verification is *half-live* already: signup step 3 genuinely uploads both documents to Cloudinary/Postgres, and sign-in already branches on the real `verificationStatus` for incomplete social signups. Only the standalone re-check screen and two "Verified" badges are mock. Deferred anyway (see Non-Goals) since real approval will route through a future admin panel.
- 7 roadmap-adjacent items turned out to be blocked on backend/schema work that doesn't exist at all (saved addresses, worker calendar, worker bio editing, dashboard analytics, earnings, notifications) — these are not wiring tasks and are out of scope for this plan.

Full per-area findings (exact file:line citations, endpoint shapes) are preserved in this session's transcript; the summary above is what's load-bearing for this design.

## Scope

**In scope**, in dependency order:

1. **Catalog rewire** — `CatalogController` (`mobile/lib/state/app_state.dart`) stops reading `MockData.pros`/`marcus` and calls the already-correct `CatalogService.fetchProsFromApi()` / `fetchProProfile()` / `fetchFavourites()` / `addFavourite()` / `removeFavourite()`. Includes fixing `fetchProsFromApi`'s response-shape bug (unwrap `{workers: [...]}`). Favourites move from name-keyed to id-keyed. This is the highest-leverage item — it unblocks the client home carousel, the favourites screen, and pro-profile viewing in one pass, and is a prerequisite for item 2.

2. **Rating/review display** — fix `Pro.fromJson` to read `avgRating`/`reviewCount`. Replace all 9 `MockData.getWorkerRating*`/`getWorkerReviewCount`/client-equivalent call sites (`models.dart`, `explore_screen.dart` ×5, `services_pricing_screen.dart`, `worker_dashboard_screen.dart`, `worker_gig_details_screen.dart`, `worker_profile_screen.dart`) with `pro.rating`/`pro.reviews` off a live-fetched `Pro`. Retire the mock helpers once nothing calls them.

3. **Messages inbox** — add inbox-list state to `ChatController` (e.g. `loadInbox()` + a conversation-summary list), mapped from `ChatService.getConversations()` (already correct, currently unused). Rewire `messages_screen.dart` off `MockData.clientThreads`/`chatThreads`. Fix the broken nav-args bug at line 216 as part of this work — it's a live bug on `main`, not just cleanup. **Cut** the "Bookings" filter tab and the "online" presence dot from the UI (both have no backend equivalent — no booking↔conversation correlation, no presence infrastructure; approved decision, not left as inert/fake UI).

4. **Reviews list (read path)** — wire the existing, currently-uncalled `ReviewService.getWorkerReviews`; add a `getClientReviews` method for the reverse direction. Confirm/thread a real `workerId`/`clientId` through whatever route args currently reach `ReviewsScreen` (audited during plan-writing, same as Phase 1's nav-site sweep). Replace the local summary/distribution math with a fold over fetched data, add pagination/loading state. **Delete** the mock-array insert in `BookingController.submitClientReview`/`submitWorkerReview` — writes already hit the DB for real via `BookingService.submitReview`/`submitWorkerReview`; leaving the local insert would double-count once reads go live.

5. **Categories browse** — add `id`/`icon`/`group` to `ServiceCategory` (or map the API response directly into it). Wire `CatalogService.fetchCategories()` (already correct, currently only used by the gig-creation category picker) into `CategoriesScreen` on init. Group by the API's `group` field instead of 3 hardcoded lists. Pass the real category `id` into Explore's filter instead of a label string (confirm/adjust Explore's filter logic to accept an id during planning). **Drop** the per-category worker-count from the UI — `GET /api/categories` doesn't return one, and adding a backend endpoint change is out of scope for this pure-mobile plan (approved decision; a fast-follow backend addition is possible later if wanted).

6. **Dead mock imports cleanup** — delete unused `mock_data.dart` imports in `job_offers_screen.dart` and `favourites_screen.dart` (zero `MockData.*` usages in either). Folded into whichever nearby task touches those files, not a standalone task.

## Non-Goals

- **Subscription/payment** (status, invoices, cancel, real Stripe checkout, update-payment-method) — deferred to its own later plan.
- **Worker verification** (standalone re-check screen, "Verified" badges, `REJECTED` state UI) — deferred; real admin approval will route through a future admin panel (separate project), not mobile-side polling of the currently-unreachable admin role.
- **Backend/schema work** for saved addresses, worker calendar/blocked-dates, worker bio editing (`PATCH /api/workers/profile` doesn't exist), worker dashboard analytics, earnings, in-app notification history — none of these are wiring tasks; they need new backend endpoints/models and, in earnings' case, a product decision first (the platform is cash-first/no-commission, so an "earnings" concept doesn't cleanly exist in the schema today).
- **Per-category worker count** — dropped from UI rather than adding a backend field (see Scope item 5).
- **"Bookings" filter tab / online presence dot** on the messages inbox — cut rather than built, since neither has backend support (see Scope item 3).

## Architecture

No new pattern. Every item reuses the controller-calls-service-calls-`ApiClient` shape already established by Phase 1's `ChatController`/`JobController` rewrites: a `*Service` class (already written and correct for every item in scope) is called by its `*Controller` (`mobile/lib/state/app_state.dart`), which the screen consumes via `Provider`/`Consumer`, replacing a direct `MockData.*` read.

## Testing

Same convention as Phase 1: `class Fake*Service extends *Service` test doubles overriding only what's needed (see `mobile/test/services/booking_service_test.dart` for the canonical pattern). `flutter analyze` must report 0 issues after every task. `flutter test` full suite must stay green modulo the one known pre-existing, unrelated `review_screen_test.dart` failure (a missing `Provider<JobController>` in that test's own setup — confirmed independent of every plan touching this codebase so far).

## Mobile Impact

All 6 scope items are entirely within `mobile/`. No backend changes in this plan (the 3 live bugs being fixed are all mobile-side: `Pro.fromJson`, `fetchProsFromApi`, the nav-args shape).
