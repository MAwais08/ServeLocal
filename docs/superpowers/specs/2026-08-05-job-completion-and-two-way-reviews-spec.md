# Complete Job & 2-Way Review System Spec

## Overview
This design spec outlines the complete end-to-end Job Completion & 2-Way Review flow for ServeLocal. It enables Workers to complete jobs, confirm cash received, and rate/review Clients, while enabling Clients to rate/review Workers, updating both backend PostgreSQL models via Prisma and mobile Flutter state seamlessly.

---

## 1. Backend Architecture (`backend/`)

### A. Database Schema (`prisma/schema.prisma`)
- **Worker Reviews Written & Client Reviews Received**:
  - Update `Worker` model to include `reviewsWritten Review[] @relation("WorkerReviewsWritten")`.
  - Update `Client` model to include `reviewsReceived Review[] @relation("ClientReviewsReceived")`.
  - Refactor `Review` model to support optional relations for author and target:
    - `authorClient Client? @relation("ClientReviewsWritten", fields: [authorClientId], references: [id])`
    - `authorWorker Worker? @relation("WorkerReviewsWritten", fields: [authorWorkerId], references: [id])`
    - `targetWorker Worker? @relation("WorkerReviewsReceived", fields: [targetWorkerId], references: [id])`
    - `targetClient Client? @relation("ClientReviewsReceived", fields: [targetClientId], references: [id])`
    - `targetWasWorker Boolean @default(true)`

### B. Controller & Routes
- **`reviews.controller.ts`**:
  - `submitReview`: Handles both Client->Worker and Worker->Client submissions based on authenticated role (`req.user?.role`).
  - `listWorkerReviews`: `GET /workers/:workerId/reviews` — returns paginated reviews received by a worker.
  - `listClientReviews`: `GET /clients/:clientId/reviews` — returns paginated reviews received by a client.

---

## 2. Mobile Frontend Architecture (`mobile/`)

### A. Worker Side Job Completion Flow (`CompleteJobScreen`)
- **Route**: `/complete-job` (arg: `Booking`).
- **Cards & Inputs**:
  - **Amount Charged Card**: `Visit fee` + `Repair & parts` with live `$Total` calculation.
  - **Cash Confirmation Card**: Interactive checkbox `Confirm cash received in full`.
  - **Rate Client Surface**: 5-star rating control, client highlight chips (`On time`, `Paid promptly`, `Clear description`, `Easy to work with`), and optional review note field.
  - **Submit Action**: Calls `BookingController.workerComplete()`, updates local state & backend API, shows success snackbar, and redirects to Earnings screen.

### B. Client Side Review Flow (`ReviewScreen`)
- **Route**: `/review` (arg: `Booking`).
- **Cards & Inputs**:
  - **Pro Info Header Card**: Displays worker avatar, name, trade, and booking reference.
  - **Star Rating Surface**: 5-star rating with dynamic verbal label (`Great job!`, `Very good`, etc.).
  - **What Stood Out Chips**: Highlight chips (`On time`, `Professional`, `Clean work`, `Good value`, `Would rehire`).
  - **Review Note Input**: Character counter (`0/500 chars`) and optional comment field.
  - **Submit Action**: Calls `BookingController.completeAndReview()`, submits review API, updates worker rating, and marks booking complete (`past`).

---

## 3. Files Modified/Created
- `backend/prisma/schema.prisma` — updated Review model relations for 2-way reviews.
- `backend/src/controllers/reviews.controller.ts` — 2-way review controller logic.
- `backend/src/routes/clients.routes.ts` & `backend/src/routes/bookings.routes.ts` — client reviews route.
- `backend/tests/reviews.test.ts` — unit tests for worker->client and client->worker reviews.
- `mobile/lib/services/review_service.dart` — new ReviewService API client.
- `mobile/lib/screens/worker/complete_job_screen.dart` — polished complete job screen.
- `mobile/lib/screens/client/review_screen.dart` — polished client review screen.
- `mobile/test/screens/worker/complete_job_screen_test.dart` — widget tests.
- `mobile/test/screens/client/review_screen_test.dart` — widget tests.

---

## 4. Verification Plan
- Backend: `npm test` in `backend/` — all review tests passing.
- Mobile: `flutter analyze` & `flutter test` in `mobile/` — 0 errors, all tests passing.
