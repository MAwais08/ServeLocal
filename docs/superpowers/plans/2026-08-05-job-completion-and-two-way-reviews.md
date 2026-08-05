# Complete Job & 2-Way Review System Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement the complete 2-way Job Completion & Review flow across backend and frontend, fixing foreign key constraints for worker->client reviews, adding client review list endpoint, creating `ReviewService` in mobile, and polishing `CompleteJobScreen` and `ReviewScreen`.

**Architecture:**
- Backend: Update `Review` schema in `schema.prisma`, update `reviews.controller.ts` for 2-way reviews, add `GET /clients/:clientId/reviews` endpoint.
- Mobile: Create `ReviewService` API client, integrate `workerComplete` and `completeAndReview` in `BookingController`, polish `CompleteJobScreen` and `ReviewScreen`.

**Tech Stack:** Node.js, Express, TypeScript, Prisma, PostgreSQL, Flutter, Dart.

---

### Task 1: Backend 2-Way Review Schema & Endpoint Refactor

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Modify: `backend/src/controllers/reviews.controller.ts`
- Modify: `backend/src/routes/clients.routes.ts`
- Modify: `backend/tests/reviews.test.ts`

- [ ] **Step 1: Refactor `Review` model relations in `schema.prisma`**

Update `schema.prisma` so `Review` supports optional `authorClient`, `authorWorker`, `targetWorker`, and `targetClient` relations.

- [ ] **Step 2: Update `reviews.controller.ts` for 2-way submission and client review listing**

Update `submitReview` to check user role (`CLIENT` vs `WORKER`), set foreign key fields, and implement `listClientReviews`.

- [ ] **Step 3: Update `reviews.test.ts`**

Add unit tests verifying both Worker->Client and Client->Worker review submissions.

- [ ] **Step 4: Commit backend changes**

```bash
git add backend/
git commit -m "feat(backend): add 2-way review support for workers and clients"
```

---

### Task 2: Mobile Review Service & Screen Polish

**Files:**
- Create: `mobile/lib/services/review_service.dart`
- Modify: `mobile/lib/state/app_state.dart`
- Modify: `mobile/lib/screens/worker/complete_job_screen.dart`
- Modify: `mobile/lib/screens/client/review_screen.dart`
- Create/Modify: `mobile/test/screens/worker/complete_job_screen_test.dart`
- Create/Modify: `mobile/test/screens/client/review_screen_test.dart`

- [ ] **Step 1: Create `ReviewService` in `mobile/lib/services/review_service.dart`**

Implement `ReviewService.submitReview(bookingId, {rating, tags, comment})` and `getWorkerReviews(workerId)`.

- [ ] **Step 2: Connect `BookingController` to `ReviewService`**

Update `workerComplete` and `completeAndReview` in `app_state.dart` to call `ReviewService.submitReview`.

- [ ] **Step 3: Polish `CompleteJobScreen` & `ReviewScreen`**

Enhance UI layout, card shadows, star controls, highlight chips, and validation feedback.

- [ ] **Step 4: Create & run widget tests**

Add widget tests for `CompleteJobScreen` and `ReviewScreen`. Run `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit mobile changes**

```bash
git add mobile/
git commit -m "feat(mobile): integrate ReviewService and polish CompleteJobScreen and ReviewScreen UI"
```
