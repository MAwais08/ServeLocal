# Database

PostgreSQL (hosted on [Neon](https://neon.tech)), accessed exclusively through Prisma (`backend/prisma/schema.prisma`, one singleton client at `backend/src/lib/prisma.ts`). No other subsystem talks to Postgres directly.

Jest tests run against the **real** Neon database (see [errorhandling.md](errorhandling.md) and [security.md](security.md) for what that implies) — there is no mocked/in-memory DB layer.

> This file reflects the schema on disk as of 2026-08-05. It supersedes the "single `User` model" description in the root `CLAUDE.md`, which predates the client/worker table split.

## Entity overview

```
Client ──┬── Booking (as client) ──┬── Review (author = Client, target = Worker)
         ├── Favourite               │
         └── JobPost ── JobOffer ────┴── AppointmentRequest ── Booking
                            │
Worker ──┬── Booking (as worker)
         ├── Category (belongs to one)
         ├── Invoice (Stripe billing history)
         ├── Gig (service listings)
         └── JobOffer

Conversation ── Message (senderId is either a Client.id or Worker.id, not FK-enforced)
OtpCode / PasswordResetCode — standalone, keyed by phone/email, no FK to Client/Worker
```

`Client` and `Worker` are **separate tables**, not a shared `User` table with a role column. There is no `Admin` table — see [security.md](security.md#admin-role-is-currently-unreachable) for the consequence of that.

## Models

### `Client` (`clients`)
Client-side account. `id, email (unique), passwordHash, fullName, phone (unique, nullable), phoneVerified, avatarUrl, location, suspended, createdAt, updatedAt`.
- `passwordHash` is `''` for accounts created via Google sign-in (see [security.md](security.md)) — never blank for password-based signups.
- `location` is free text (no geocoding), matching `Worker.serviceArea`'s precedent.
- Relations: `bookingsAsClient`, `favourites`, `reviewsWritten`, `jobPosts`.

### `Worker` (`workers`)
Worker-side account, profile, and billing state combined into one row (not split further).
`id, email (unique), passwordHash, fullName, phone (unique, nullable), phoneVerified, avatarUrl, location, suspended, categoryId → Category, trade, bio, serviceArea, visitFee (Decimal 10,2), verificationStatus, govIdUrl, insuranceDocUrl, stripeCustomerId (unique), stripeSubscriptionId (unique), subscriptionStatus, currentPeriodEnd, createdAt, updatedAt`.
- Relations: `bookingsAsWorker`, `reviewsReceived`, `jobOffers`, `invoices`, `gigs`.
- A worker is assigned exactly one `Category` at signup (defaults to whatever category `findFirst()` returns, auto-creating one if none exist — see signup flow in [architecture.md](architecture.md)).

### `Category` (`categories`)
`id, name (unique), group, icon, sortOrder, active, createdAt`. Never hard-deleted — `active` is toggled by the admin "hide/show" endpoints. Relations: `workers`, `jobPosts`, `gigs`.

### `Booking` (`bookings`)
Direct-booking and job-marketplace bookings share this one model. `clientId → Client`, `workerId → Worker`, `scheduledAt, address, description, photoUrl, finalAmount (Decimal, nullable), cashConfirmed, proposedAt, status, createdAt, updatedAt`. Indexed on `clientId` and `workerId`.
- `finalAmount` stays unset for bookings created from a confirmed `AppointmentRequest` (job-marketplace path) — same as the direct-booking path.
- No FK/unique constraint ties a `Booking` to the `AppointmentRequest`/`JobOffer` it came from — see the TOCTOU note in [security.md](security.md).

### `Favourite` (`favourites`)
`clientId → Client` (cascade delete), `workerId` (no FK — stores a `Worker.id` but isn't declared as a relation in the schema). `@@unique([clientId, workerId])` prevents duplicate favourites.

### `Review` (`reviews`)
Bidirectional reviews tied to a completed `Booking`. `bookingId → Booking` (cascade), `authorId → Client`, `targetId → Worker`, `targetWasWorker` (default `true`), `rating (Int), tags (String[]), comment`. `@@unique([bookingId, authorId])` — one review per author per booking. Indexed on `targetId`.
- The schema hard-codes `author: Client` and `target: Worker` — a worker cannot currently be the `author` of a `Review` row despite `targetWasWorker` implying the field was designed to support the reverse direction. Confirm current controller behavior before assuming worker→client reviews exist.

### `Invoice` (`invoices`)
Stripe invoice mirror. `workerId → Worker` (cascade), `stripeInvoiceId (unique), amount (Decimal), status, createdAt`. Indexed on `workerId`. No `REFUNDED` status — see [security.md](security.md).

### `Conversation` (`conversations`) / `Message` (`messages`)
`Conversation`: `participantOneId, participantTwoId` — an undirected pair, canonically ordered (`[idA, idB].sort()`) so `@@unique([participantOneId, participantTwoId])` behaves as an undirected edge. Neither participant field is a declared FK to `Client`/`Worker` (a participant can be either).
`Message`: `conversationId → Conversation` (cascade), `senderId` (same non-FK pattern), `content`/`imageUrl` (mutually exclusive), `jobOfferId → JobOffer` / `appointmentRequestId → AppointmentRequest` (exactly one of the four content fields is set per message), `readAt`. Indexed on `conversationId`.

### `JobPost` (`job_posts`) / `JobOffer` (`job_offers`) / `AppointmentRequest` (`appointment_requests`)
The reverse-marketplace flow: a `Client` posts a `JobPost` (category, title, description, `photoUrls[]`, address, `areaLabel`, urgency, budget mode/min/max, status); workers browse and send a `JobOffer` (price, `estimatedMinutes`, message) — `@@unique([jobPostId, workerId])` caps one offer per worker per post; the client accepts one, and the accepted worker proposes an `AppointmentRequest` (start/end time, address) that the client confirms into a real `Booking`.
`AppointmentRequestStatus` only has `PENDING`/`CONFIRMED` — no `DECLINED`/`CANCELLED` state exists at the schema level.

### `Gig` (`gigs`)
Worker service-catalog listing. `workerId → Worker` (cascade), `categoryId → Category`, `title, description, price (Decimal), priceType, estimatedDurationMinutes, turnaround, whatsIncluded (String[]), photoUrls (String[]), active, viewsCount, bookingsCount, createdAt, updatedAt`. Indexed on `workerId` and `(categoryId, active)`.

### `OtpCode` (`otp_codes`) / `PasswordResetCode` (`password_reset_codes`)
Standalone tables, no FK to `Client`/`Worker` — looked up by `phone`/`email` directly. Both follow the same shape: `code, expiresAt, verified`/`used, createdAt`, indexed on the lookup field. 5-minute TTL for both (`OTP_TTL_MINUTES` / `RESET_CODE_TTL_MINUTES` in their respective services). `OtpCode` is the legacy Twilio-SMS path — Firebase phone auth (see [architecture.md](architecture.md)) verifies phone numbers without writing to this table.

## Enums

| Enum | Values | Notes |
| --- | --- | --- |
| `UserRole` | `CLIENT, WORKER, ADMIN` | Not a column on any model — only used as the string value inside a signed JWT's `role` claim. `ADMIN` is never assigned by any code path; see [security.md](security.md#admin-role-is-currently-unreachable). |
| `VerificationStatus` | `UNSUBMITTED, PENDING, APPROVED, REJECTED` | Worker doc-verification state. No intermediate "in review" beyond `PENDING`. |
| `SubscriptionStatus` | `INACTIVE, TRIALING, ACTIVE, PAST_DUE, CANCELED` | Written only by the Stripe webhook handler, never by a client-facing endpoint. |
| `BookingStatus` | `PENDING, ACCEPTED, DECLINED, IN_PROGRESS, COMPLETED, CANCELLED` | |
| `InvoiceStatus` | `PAID, OPEN, VOID, UNCOLLECTIBLE` | No `REFUNDED` value. |
| `JobUrgency` | `ASAP, SAME_DAY, THIS_WEEK, FLEXIBLE` | Note: the `createJobPost` Zod schema currently only accepts `ASAP \| THIS_WEEK \| FLEXIBLE` — `SAME_DAY` exists at the DB/enum level but is unreachable through that validator; re-check the validator before relying on it client-side. |
| `JobBudgetMode` | `FIXED, HOURLY, OPEN_TO_QUOTES, SET_RANGE` | Same caveat: `createJobPost`'s validator only accepts `OPEN_TO_QUOTES \| SET_RANGE`. |
| `JobPostStatus` | `ACTIVE, IN_PROGRESS, FILLED, COMPLETED, CANCELLED` | |
| `JobOfferStatus` | `PENDING, ACCEPTED, DECLINED, WITHDRAWN` | |
| `AppointmentRequestStatus` | `PENDING, CONFIRMED` | |
| `GigPriceType` | `FIXED, HOURLY, STARTING_AT` | |

## Migrations

19 migrations under `backend/prisma/migrations/`, from `20260704102217_init` through `20260731111500_add_gig_model`. The `init` migration already creates `clients`/`workers` as separate tables — there is no later migration that "splits" a prior unified table, despite `docs/superpowers/plans/` containing later-dated plans titled around a client/worker table separation. Treat the current `schema.prisma` as ground truth over migration file names or plan titles when they disagree.

Run `npx prisma migrate dev --name <name>` after editing `schema.prisma`; `npx prisma studio` to browse data directly.
