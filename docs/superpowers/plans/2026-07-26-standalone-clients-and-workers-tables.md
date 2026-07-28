# Standalone `clients` and `workers` Tables Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `User` table with standalone `clients` (`Client`) and `workers` (`Worker`) tables in PostgreSQL schema via Prisma.

**Architecture:** Create `Client` and `Worker` models, link domain relations directly to `Client` and `Worker`, update Auth & User controllers, and verify full test suite.

**Tech Stack:** Node.js, Express, TypeScript, Prisma ORM, PostgreSQL, Flutter.

## Global Constraints
- Light mode only, zero commission model, cash direct.
- `backend/`: `npm test` passing.
- `mobile/`: `flutter analyze` 0 issues, `flutter test` 26 passing.

---

### Task 1: Update Prisma Schema & Push `clients` and `workers` Tables
**Files:**
- Modify: `backend/prisma/schema.prisma`

- [ ] **Step 1: Replace User/WorkerProfile models in `backend/prisma/schema.prisma` with `Client` and `Worker` models**
Define `Client` (`clients`) and `Worker` (`workers`) models and update all foreign key relations in `Booking`, `Favourite`, `Review`, `Invoice`, `Conversation`, `Message`, `JobPost`, `JobOffer`.

- [ ] **Step 2: Push database schema changes**
Run: `npx prisma db push --force-reset` in `backend/`

- [ ] **Step 3: Generate Prisma Client**
Run: `npx prisma generate` in `backend/`

---

### Task 2: Refactor Backend Middleware & Controllers
**Files:**
- Modify: `backend/src/middleware/auth.ts`
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/controllers/users.controller.ts`
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/src/controllers/subscriptions.controller.ts`
- Modify: `backend/src/controllers/bookings.controller.ts`
- Modify: `backend/src/controllers/reviews.controller.ts`
- Modify: `backend/src/controllers/chat.controller.ts`
- Modify: `backend/src/controllers/favourites.controller.ts`
- Modify: `backend/src/controllers/jobPosts.controller.ts`

- [ ] **Step 1: Update Auth Middleware & Auth Controller**
Update `requireAuth` in `backend/src/middleware/auth.ts` and `signup`/`login` in `backend/src/controllers/auth.controller.ts` to query `prisma.client` or `prisma.worker`.

- [ ] **Step 2: Update User & Worker Controllers**
Update `getCurrentUser`, `updateCurrentUser`, `createWorkerProfile`, `getWorkerProfile`, `searchWorkers`, `uploadGovId`, `uploadInsurance`.

- [ ] **Step 3: Run backend test suite**
Run: `npm test` in `backend/`
Expected: PASS

---

### Task 3: Verify Mobile App & All End-to-End Test Suites
**Files:**
- Modify: `mobile/lib/models/models.dart`
- Modify: `mobile/lib/services/auth_service.dart`

- [ ] **Step 1: Run Flutter static analysis & tests**
Run: `flutter analyze` in `mobile/` (Expected: 0 issues)
Run: `flutter test` in `mobile/` (Expected: 26 passing)
