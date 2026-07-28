# Technical Design: Standalone `clients` and `workers` Database Tables

## Overview
This design restructures the ServLocal database schema into two completely independent tables: `clients` (`Client` model) and `workers` (`Worker` model) in PostgreSQL via Prisma.

---

## 1. Schema Specifications

### `Client` Model (`clients`)
Contains all client account identity and location fields:
- `id`: String (UUID, primary key)
- `email`: String (unique)
- `passwordHash`: String
- `fullName`: String
- `phone`: String? (unique)
- `phoneVerified`: Boolean (default: false)
- `location`: String?
- `avatarUrl`: String?
- `suspended`: Boolean (default: false)
- `createdAt`: DateTime
- `updatedAt`: DateTime

### `Worker` Model (`workers`)
Contains all worker account identity, pro profile fields, verification documents, and subscription state:
- `id`: String (UUID, primary key)
- `email`: String (unique)
- `passwordHash`: String
- `fullName`: String
- `phone`: String? (unique)
- `phoneVerified`: Boolean (default: false)
- `location`: String?
- `avatarUrl`: String?
- `suspended`: Boolean (default: false)
- `categoryId`: String (FK -> Category)
- `trade`: String
- `bio`: String?
- `serviceArea`: String?
- `visitFee`: Decimal (10, 2)
- `verificationStatus`: VerificationStatus
- `govIdUrl`: String?
- `insuranceDocUrl`: String?
- `stripeCustomerId`: String? (unique)
- `stripeSubscriptionId`: String? (unique)
- `subscriptionStatus`: SubscriptionStatus
- `currentPeriodEnd`: DateTime?
- `createdAt`: DateTime
- `updatedAt`: DateTime

---

## 2. Relational Updates
- **`Booking`**: Links directly to `client` (`Client`) and `worker` (`Worker`).
- **`JobPost`**: Links directly to `client` (`Client`).
- **`JobOffer`**: Links directly to `worker` (`Worker`).
- **`Favourite`**: Links `client` (`Client`) to `worker` (`Worker`).
- **`Invoice`**: Links directly to `worker` (`Worker`).
- **`Review`**: Links `author` (`Client`) and `target` (`Worker`).

---

## 3. Auth & Middleware Updates
- **`signup` & `login`**: Look up in `clients` or `workers` table based on target role.
- **`requireAuth`**: Decodes JWT token (`{ userId, role }`) and fetches `req.user` from `prisma.client` or `prisma.worker`.
- **`GET /api/users/me`**: Fetches from `clients` or `workers` based on authenticated role.

---

## 4. Verification Plan
- Run `npx prisma db push --force-reset` to push new `clients` and `workers` tables to Neon PostgreSQL.
- Run `npx prisma generate`.
- Run `npm test` in `backend/` to verify all 227+ backend tests pass.
- Run `flutter analyze` and `flutter test` in `mobile/`.
