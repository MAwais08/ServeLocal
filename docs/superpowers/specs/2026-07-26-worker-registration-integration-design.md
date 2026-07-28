# Worker Registration & Mock Subscription Integration Design

## Overview
This design spec details the end-to-end integration of the Worker Sign-Up experience in the ServLocal Flutter mobile app (`mobile/`) with the Node.js Express PostgreSQL backend (`backend/`). 

The flow encompasses account creation, 6-digit SMS OTP verification, pro profile creation (avatar, trade selection, location, radius, verification docs), and mock Stripe subscription activation to transition the worker profile status to `TRIALING` / `ACTIVE` in PostgreSQL.

---

## Subsystem Architecture & Components

### 1. Backend Extensions (`backend/`)

#### A. Mock Trial Subscription Endpoint (`POST /api/subscriptions/mock-trial`)
- **Route**: `POST /api/subscriptions/mock-trial`
- **Auth**: `requireAuth`
- **Behavior**: Sets `subscriptionStatus` to `'TRIALING'` on the authenticated user's `WorkerProfile` record in PostgreSQL. Generates a 30-day `currentPeriodEnd` date.
- **Response**: `{ subscriptionStatus: 'TRIALING', currentPeriodEnd: ISOString }`

#### B. Worker Profile Creation & Idempotent Update (`POST /api/workers/profile`)
- **Route**: `POST /api/workers/profile`
- **Auth**: `requireAuth`
- **Payload**:
  ```json
  {
    "categoryId": "UUID",
    "trade": "Plumbing",
    "bio": "Optional bio text",
    "serviceArea": "Lahore, Pakistan · 10 mi",
    "visitFee": 50
  }
  ```
- **Behavior**: Finds or creates the `WorkerProfile` for `userId`. Updates `user.role` to `'WORKER'`.

---

### 2. Mobile Flutter Flow (`mobile/`)

```
[Step 1: Account Credentials] -> [Step 2: Verify Phone OTP] -> [Step 3: Pro Profile Setup] -> [Step 4: Plan & Mock Payment] -> [Step 5: You're Live!]
```

#### Step 1: Account Credentials (`WorkerRegistrationScreen` Step 1)
- Validates Name, Email, Phone, Password.
- Stores values in `SignupController.draft`.
- Sets `SessionState.role = UserRole.pro`.
- Navigates to `Routes.verifyPhone`.

#### Step 2: Phone OTP Verification (`VerifyPhoneScreen`)
- Submits 6-digit OTP code to `POST /api/auth/verify-otp`.
- Submits user registration to `POST /api/auth/signup` (`role: "WORKER"`).
- On success, navigates back to `WorkerRegistrationScreen` with `{ 'step': 3 }`.

#### Step 3: Pro Profile Setup (`WorkerRegistrationScreen` Step 3)
- **Avatar Upload**: Calls `AuthService.uploadAvatar(bytes)` (`POST /api/users/me/avatar`).
- **Location**: Calls `AuthService.updateLocation(location)` (`PATCH /api/users/me`).
- **Trade & Category Mapping**: Fetches active categories from `GET /api/categories` to match trade name (e.g. Plumbing) with Category ID.
- **Worker Profile**: Calls `AuthService.createWorkerProfile(...)` (`POST /api/workers/profile`).
- Navigates to `Routes.workerPlan`.

#### Step 4: Choose Plan & Mock Payment (`WorkerPlanScreen` Step 4)
- Validates frontend card fields (Card Number, Expiry, CVV, Cardholder Name).
- Calls `AuthService.startMockTrial()` (`POST /api/subscriptions/mock-trial`).
- Adopts updated `AppUser` into `SessionState`.
- Navigates to `Routes.workerLive`.

#### Step 5: You're Live! (`WorkerLiveScreen`)
- Displays live trial badge and provides one-tap navigation to `Routes.workerDashboard`.

---

## Verification Plan

### Automated Backend Tests (`backend/tests/subscriptions.test.ts` & `workers.test.ts`)
- Test `POST /api/subscriptions/mock-trial` sets `subscriptionStatus` to `'TRIALING'`.
- Test `POST /api/workers/profile` creates worker profile with matching `categoryId` and `trade`.

### Automated Flutter Tests (`mobile/test/`)
- Run `flutter analyze` (expected: 0 issues).
- Run `flutter test` (all tests passing).
