# Worker Gig Backend API & Data Model Design

## Overview

This specification defines the backend data model, API endpoints, authorization rules, and testing requirements for **Worker Service Gigs** (`Gig`). Gigs allow workers to list structured services with fixed, hourly, or starting-at pricing, photos, and duration estimates. Clients browse, search, and view gig details, while workers create, pause/activate, edit, and manage their gig offerings.

## Non-Negotiable Constraints & Business Rules

1. **No Commission**: The platform charges no commissions on jobs or bookings. Workers pay a flat $5/month subscription to be listed.
2. **Gating for Gig Creation & Public Discovery**:
   - Creating or editing gigs (`POST /api/gigs`, `PATCH /api/gigs/:id`) requires the caller to be an authenticated `WORKER` who is `APPROVED` for verification, not `suspended`, and has an `ACTIVE` or `TRIALING` subscription status.
   - Public discovery (`GET /api/gigs`) only returns active gigs (`active: true`) whose owning worker is verified (`APPROVED`), non-suspended, and has an `ACTIVE`/`TRIALING` subscription.
3. **Flexible Categories**: Workers can create gigs in any active `Category` (not restricted solely to their primary `categoryId`).
4. **Photo Uploads**: Gig image uploads use the existing Cloudinary service (`uploadBuffer`), supporting `file`, `photo`, `image`, or `avatar` form fields with a 5 MB file size limit.

---

## 1. Database Schema (`backend/prisma/schema.prisma`)

### Enum Definition

```prisma
enum GigPriceType {
  FIXED
  HOURLY
  STARTING_AT
}
```

### Model Definition

```prisma
model Gig {
  id                       String       @id @default(uuid())
  workerId                 String
  worker                   Worker       @relation(fields: [workerId], references: [id], onDelete: Cascade)
  categoryId               String
  category                 Category     @relation(fields: [categoryId], references: [id])
  title                    String
  description              String
  price                    Decimal      @db.Decimal(10, 2)
  priceType                GigPriceType @default(FIXED)
  estimatedDurationMinutes Int?
  photoUrls                String[]
  active                   Boolean      @default(true)
  viewsCount               Int          @default(0)
  bookingsCount            Int          @default(0)
  createdAt                DateTime     @default(now())
  updatedAt                DateTime     @updatedAt

  @@index([workerId])
  @@index([categoryId, active])
  @@map("gigs")
}
```

### Updated Existing Relations

- `Worker` model gains `gigs Gig[]`
- `Category` model gains `gigs Gig[]`

---

## 2. API Endpoints & Request Specifications

Mounted at `/api/gigs` in `backend/src/app.ts`.

### 2.1 `POST /api/gigs` (Create Gig)
- **Auth**: `requireAuth`
- **Permissions**: `req.user.role === 'WORKER'`. Worker must have `verificationStatus === 'APPROVED'`, `subscriptionStatus` in `['ACTIVE', 'TRIALING']`, and `suspended === false`. Otherwise returns `403 Forbidden`.
- **Validation Schema (Zod)**:
  - `categoryId`: `z.string().uuid()` (must match an active `Category`; 400 if nonexistent or inactive)
  - `title`: `z.string().min(3).max(100)`
  - `description`: `z.string().min(10)`
  - `price`: `z.number().positive()`
  - `priceType`: `z.enum(['FIXED', 'HOURLY', 'STARTING_AT'])`
  - `estimatedDurationMinutes`: `z.number().int().positive().optional()`
  - `photoUrls`: `z.array(z.string().url()).optional()`
- **Status Codes**:
  - `201 Created`: Returns created `Gig` JSON object.
  - `400 Bad Request`: Validation failure or category not active.
  - `401 Unauthorized`: Not authenticated.
  - `403 Forbidden`: Not a verified/active worker.

### 2.2 `GET /api/gigs/me` (My Gigs - Worker Self)
- **Auth**: `requireAuth`
- **Permissions**: `req.user.role === 'WORKER'`
- **Status Codes**:
  - `200 OK`: Returns array of `Gig` objects created by the logged-in worker, ordered by `createdAt: 'desc'`. Includes both active (`active: true`) and paused (`active: false`) gigs.
  - `401 Unauthorized`: Not authenticated.

### 2.3 `GET /api/gigs` (Public Gig Discovery / Search)
- **Auth**: None (Public)
- **Query Parameters**:
  - `categoryId` (optional string UUID)
  - `query` (optional string substring filter on `title` or `description`, case-insensitive)
  - `page` (optional integer, default 1)
  - `limit` (optional integer, default 20)
- **Filtering Rules**:
  - `active === true`
  - `worker.verificationStatus === 'APPROVED'`
  - `worker.subscriptionStatus` in `['ACTIVE', 'TRIALING']`
  - `worker.suspended === false`
  - `category.active === true`
- **Status Codes**:
  - `200 OK`: `{ gigs: GigWithWorkerSummary[], total: number, page: number, limit: number }`

### 2.4 `GET /api/gigs/:id` (Public Gig Detail)
- **Auth**: None (Public)
- **Behavior**: Retrieves gig with category info and worker summary (`fullName`, `avatarUrl`, `trade`, `visitFee`). Atomically increments `viewsCount`.
- **Status Codes**:
  - `200 OK`: Returns detailed `Gig` object.
  - `404 Not Found`: Gig does not exist.

### 2.5 `PATCH /api/gigs/:id` (Update Gig)
- **Auth**: `requireAuth`
- **Permissions**: Must be the worker who owns the gig (`gig.workerId === req.user.userId`). Returns `403 Forbidden` if another worker attempts modification.
- **Validation Schema (Zod)**:
  - Partial updates for `title`, `description`, `price`, `priceType`, `estimatedDurationMinutes`, `photoUrls`, `active` (boolean).
  - If `categoryId` is updated, must be active.
- **Status Codes**:
  - `200 OK`: Returns updated `Gig` object.
  - `400 Bad Request`: Invalid fields.
  - `403 Forbidden`: Not owner of the gig.
  - `404 Not Found`: Gig does not exist.

### 2.6 `DELETE /api/gigs/:id` (Delete Gig)
- **Auth**: `requireAuth`
- **Permissions**: Owner only (`403` if not owner).
- **Status Codes**:
  - `200 OK`: `{ message: 'Gig deleted successfully' }`
  - `403 Forbidden`: Not owner.
  - `404 Not Found`: Gig does not exist.

### 2.7 `POST /api/gigs/photos` (Upload Gig Photo)
- **Auth**: `requireAuth` (Worker role)
- **Behavior**: Uses Cloudinary buffer upload. Accepts multipart form data with field name `file`, `photo`, `image`, or `avatar`.
- **Status Codes**:
  - `200 OK`: `{ photoUrl: string }`
  - `400 Bad Request`: No file uploaded.

---

## 3. Test & Verification Plan

### Test File: `backend/tests/gigs.test.ts`
Uses Jest + Supertest running against the Neon Postgres database.

1. **Schema & Migration**:
   - Prisma model creation and relation checks.
2. **Creation Endpoint (`POST /api/gigs`)**:
   - Verified active worker creates gig successfully (201).
   - Unapproved or unpaid worker gets 403 Forbidden.
   - Non-worker or client role gets 403 Forbidden.
   - Nonexistent category ID gets 400 Bad Request.
   - Hidden/inactive category gets 400 Bad Request.
   - Invalid Zod payload (short title/description, negative price) gets 400 Bad Request.
3. **Worker Self List (`GET /api/gigs/me`)**:
   - Returns all owned active & inactive gigs sorted by date.
4. **Public List & Search (`GET /api/gigs`)**:
   - Returns active gigs of active/verified workers.
   - Excludes paused gigs (`active: false`).
   - Excludes gigs from suspended workers or workers with `INACTIVE`/`CANCELED` subscriptions.
   - Filter by `categoryId` works.
   - Keyword `query` search works.
5. **Gig Details (`GET /api/gigs/:id`)**:
   - Increments `viewsCount` by 1.
   - Returns 404 for nonexistent gig ID.
6. **Update (`PATCH /api/gigs/:id`)**:
   - Owner can update title, price, and toggle `active: false` (pause).
   - Non-owner worker gets 403 Forbidden.
7. **Deletion (`DELETE /api/gigs/:id`)**:
   - Owner can delete gig.
   - Non-owner gets 403.
8. **Photo Upload (`POST /api/gigs/photos`)**:
   - Upload buffer returns mock Cloudinary URL in test env.
