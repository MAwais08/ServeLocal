# Technical Design: Separate Client and Worker Profiles in PostgreSQL

## Overview
This specification details the database schema migration and architecture enhancement to separate Client and Worker profiles cleanly in PostgreSQL via Prisma ORM.

---

## 1. Problem Statement & Motivation
Currently:
- General user information (e.g. `fullName`, `phone`, `email`, `location`, `avatarUrl`) is stored in the core `users` table.
- Worker-specific fields (e.g. `trade`, `serviceArea`, `visitFee`, `govIdUrl`, `insuranceDocUrl`, `stripeCustomerId`, `subscriptionStatus`) are stored in `worker_profiles`.
- Client-specific preferences (e.g. `defaultAddress`, `savedNotes`, `preferredCategories`) currently lack a dedicated profile table.

To achieve clear domain separation and support future client-specific settings while keeping authentication unified, we introduce an explicit `ClientProfile` model (`client_profiles` table) alongside the existing `WorkerProfile` model (`worker_profiles` table).

---

## 2. Database Schema Design (Prisma)

### `User` Model (`users`)
Holds central authentication credentials, user role, and security flags:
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

  bookingsAsClient Booking[]      @relation("ClientBookings")
  bookingsAsWorker Booking[]      @relation("WorkerBookings")
  favourites       Favourite[]
  reviewsWritten   Review[]       @relation("ReviewsWritten")
  reviewsReceived  Review[]       @relation("ReviewsReceived")
  conversationsAsParticipantOne Conversation[] @relation("ConversationsAsParticipantOne")
  conversationsAsParticipantTwo Conversation[] @relation("ConversationsAsParticipantTwo")
  messagesSent                   Message[]
  jobPosts  JobPost[]
  jobOffers JobOffer[]

  @@map("users")
}
```

### `ClientProfile` Model (`client_profiles`)
Dedicated table for client-specific attributes & preferences:
```prisma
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

### `WorkerProfile` Model (`worker_profiles`)
Dedicated table for worker-specific attributes, documents, & Stripe subscription state:
```prisma
model WorkerProfile {
  id                   String             @id @default(uuid())
  userId               String             @unique
  user                 User               @relation(fields: [userId], references: [id], onDelete: Cascade)
  categoryId           String
  category             Category           @relation(fields: [categoryId], references: [id])
  trade                String
  bio                  String?
  serviceArea          String?
  visitFee             Decimal            @db.Decimal(10, 2)
  verificationStatus   VerificationStatus @default(UNSUBMITTED)
  govIdUrl             String?
  insuranceDocUrl      String?
  stripeCustomerId     String?            @unique
  stripeSubscriptionId String?            @unique
  subscriptionStatus   SubscriptionStatus @default(INACTIVE)
  currentPeriodEnd     DateTime?
  createdAt            DateTime           @default(now())
  updatedAt            DateTime           @updatedAt

  invoices Invoice[]

  @@map("worker_profiles")
}
```

---

## 3. Backend Controller & Registration Flow Adjustments
1. **`POST /api/auth/signup`**:
   - Creates the `User` record.
   - If `role === 'CLIENT'`, automatically initializes `ClientProfile` via `prisma.clientProfile.create`.
   - If `role === 'WORKER'`, initializes `WorkerProfile` during Step 3 profile setup or signup.
2. **`GET /api/users/me`**:
   - Includes `clientProfile` and `workerProfile` relations to return role-appropriate metadata to the client app.

---

## 4. Verification Plan
- **Prisma Schema Generation**: Run `npx prisma db push` or `npx prisma migrate dev` to update Neon PostgreSQL schema.
- **Backend Test Suite**: Run `npm test` in `backend/` (verify 227+ passing Jest tests).
- **Mobile Verification**: Run `flutter analyze` and `flutter test` in `mobile/`.
