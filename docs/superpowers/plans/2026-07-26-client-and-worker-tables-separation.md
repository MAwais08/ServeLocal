# Separate Client and Worker Profiles Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Create explicit `ClientProfile` model in PostgreSQL schema via Prisma, migrate existing data, and update user endpoint representations to return separated client and worker profiles.

**Architecture:** Add `ClientProfile` model linked 1-to-1 with `User` (`userId`), update `POST /api/auth/signup` to create `ClientProfile` for client accounts, and include relation in `GET /api/users/me`.

**Tech Stack:** Node.js, Express, TypeScript, Prisma ORM, PostgreSQL.

## Global Constraints
- Light mode only, zero commission model, cash direct.
- `backend/`: `npm test` passing (227 passing).
- `mobile/`: `flutter analyze` 0 issues, `flutter test` 26 passing.

---

### Task 1: Update Prisma Schema & Push Migration
**Files:**
- Modify: `backend/prisma/schema.prisma`

- [ ] **Step 1: Update `backend/prisma/schema.prisma` with `ClientProfile` model**

Add `ClientProfile` model and `clientProfile ClientProfile?` relation to `User`:
```prisma
model User {
  id            String   @id @default(uuid())
  email         String   @unique
  passwordHash  String
  fullName      String
  location      String?
  phone         String?  @unique
  phoneVerified Boolean  @default(false)
  role          UserRole @default(CLIENT)
  avatarUrl     String?
  suspended     Boolean  @default(false)
  createdAt     DateTime @default(now())
  updatedAt     DateTime @updatedAt

  clientProfile ClientProfile?
  workerProfile WorkerProfile?
  ...
}

model ClientProfile {
  id                  String   @id @default(uuid())
  userId              String   @unique
  user                User     @relation(fields: [userId], references: [id], onDelete: Cascade)
  defaultAddress      String?
  preferredCategories String[] @default([])
  notes               String?
  createdAt           DateTime @default(now())
  updatedAt           DateTime @updatedAt

  @@map("client_profiles")
}
```

- [ ] **Step 2: Generate Prisma Client & Push DB Schema**
Run: `npx prisma db push` in `backend/`

- [ ] **Step 3: Verify Prisma Client generation**
Run: `npx prisma generate` in `backend/`

---

### Task 2: Update Auth Controller to Initialize Client Profile on Signup
**Files:**
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/controllers/users.controller.ts`
- Test: `backend/tests/users.test.ts`

- [ ] **Step 1: Update `signup` controller in `backend/src/controllers/auth.controller.ts`**
Ensure that when a client signs up (`role === 'CLIENT'`), `prisma.clientProfile.create` is invoked or included in `prisma.user.create({ data: { ..., clientProfile: { create: {} } } })`.

- [ ] **Step 2: Update `getCurrentUser` in `backend/src/controllers/users.controller.ts`**
Include `clientProfile: true` in `prisma.user.findUnique({ where: { id: userId }, include: { clientProfile: true, workerProfile: true } })`.

- [ ] **Step 3: Run backend test suite**
Run: `npm test` in `backend/`
Expected: 227+ passing tests.

---

### Task 3: Mobile Model Updates & Full System Verification
**Files:**
- Modify: `mobile/lib/models/models.dart`
- Modify: `mobile/lib/services/auth_service.dart`

- [ ] **Step 1: Update `AppUser` model in `mobile/lib/models/models.dart`**
Add optional `clientProfile` fields/map if present in JSON.

- [ ] **Step 2: Run Flutter static analysis & tests**
Run: `flutter analyze` in `mobile/` (Expected: 0 issues)
Run: `flutter test` in `mobile/` (Expected: 26 passing)
