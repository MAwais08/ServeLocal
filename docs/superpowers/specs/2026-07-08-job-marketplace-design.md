# Job Marketplace (Reverse Marketplace) Design

**Status:** Approved, ready for implementation planning.

## Goal

Build the "Post a Job" reverse-marketplace flow shown in the approved design (`Design/ServLocal App (standalone).html`, screens Z1–Z4): a client who doesn't know which worker to hire posts a job, verified workers browse and send offers, the client accepts one, the accepted worker proposes a specific appointment, and confirming that appointment creates the actual `Booking`. This closes the "Quote/Appointment negotiation cards" item queued in `CLAUDE.md`, expanded per explicit user direction to include the full reverse-marketplace flow (not just the chat message types in isolation).

This coexists with — does not replace — the existing direct flow where a client finds a specific worker via search and calls `POST /api/bookings` directly.

## Non-Goals (explicitly out of scope)

- No changes to the existing direct-booking flow (`POST /api/bookings` and its lifecycle) beyond how a `Booking` gets created as a *new* possible entry point (appointment confirmation).
- No cap on the number of offers a job post can receive, and no auto-expiry for stale job posts. A client manually accepts/cancels.
- No explicit "decline an appointment" endpoint — the mockup shows only a Confirm action on that card. If a proposed time doesn't work, the client says so via an ordinary chat message and the worker proposes again.
- No geocoding, lat/lng, or distance-based sorting anywhere — matches this schema's existing free-text `location`/`serviceArea` precedent.
- Freeform "Custom Quote" messages outside this flow are not supported — a quote card only ever originates from a `JobOffer` against a `JobPost`.
- No push notifications for new job posts, offers, or appointment proposals — same REST/polling model the rest of chat already uses.

## Data Model

```prisma
enum JobUrgency {
  ASAP
  THIS_WEEK
  FLEXIBLE
}

enum JobBudgetMode {
  OPEN_TO_QUOTES
  SET_RANGE
}

enum JobPostStatus {
  ACTIVE
  FILLED
  CANCELLED
}

enum JobOfferStatus {
  PENDING
  ACCEPTED
  DECLINED
}

enum AppointmentRequestStatus {
  PENDING
  CONFIRMED
}

model JobPost {
  id          String        @id @default(uuid())
  clientId    String
  client      User          @relation(fields: [clientId], references: [id], onDelete: Cascade)
  categoryId  String
  category    Category      @relation(fields: [categoryId], references: [id])
  title       String
  description String
  photoUrls   String[]
  address     String        // private -- withheld from browsing workers until their offer is accepted
  areaLabel   String        // public -- e.g. "Market St area", shown to browsing workers
  urgency     JobUrgency
  budgetMode  JobBudgetMode
  budgetMin   Decimal?      @db.Decimal(10, 2)
  budgetMax   Decimal?      @db.Decimal(10, 2)
  status      JobPostStatus @default(ACTIVE)
  createdAt   DateTime      @default(now())
  updatedAt   DateTime      @updatedAt

  offers JobOffer[]

  @@index([clientId])
  @@index([categoryId, status])
  @@map("job_posts")
}

model JobOffer {
  id               String          @id @default(uuid())
  jobPostId        String
  jobPost          JobPost         @relation(fields: [jobPostId], references: [id], onDelete: Cascade)
  workerId         String
  worker           User            @relation(fields: [workerId], references: [id], onDelete: Cascade)
  price            Decimal         @db.Decimal(10, 2)
  estimatedMinutes Int
  message          String
  status           JobOfferStatus  @default(PENDING)
  createdAt        DateTime        @default(now())
  updatedAt        DateTime        @updatedAt

  appointmentRequests AppointmentRequest[]
  messages            Message[]

  @@unique([jobPostId, workerId])
  @@map("job_offers")
}

model AppointmentRequest {
  id                String                    @id @default(uuid())
  jobOfferId        String
  jobOffer          JobOffer                  @relation(fields: [jobOfferId], references: [id], onDelete: Cascade)
  proposedStartTime DateTime                  // matches Booking.scheduledAt's existing ISO-datetime convention
  proposedEndTime   DateTime                  // display-only -- Booking has no duration field, so this never gets written anywhere
  proposedAddress   String
  status            AppointmentRequestStatus  @default(PENDING)
  createdAt         DateTime                  @default(now())

  messages Message[]

  @@map("appointment_requests")
}
```

`Message` gains two more nullable reference columns, extending the existing content/imageUrl exclusivity rule to "exactly one of these four is set per message":

```prisma
model Message {
  // ...existing fields (content, imageUrl)...
  jobOfferId           String?
  jobOffer             JobOffer?           @relation(fields: [jobOfferId], references: [id])
  appointmentRequestId String?
  appointmentRequest   AppointmentRequest? @relation(fields: [appointmentRequestId], references: [id])
}
```

## Endpoints

### Job posts (client-facing creation, worker-facing browsing)

| Endpoint | Who | Behavior |
|---|---|---|
| `POST /api/job-posts` | any authenticated non-admin user | Creates a `JobPost`. No role gate (matches `createBooking`'s existing permissive precedent). |
| `GET /api/job-posts` | approved, non-suspended, active-subscription worker | Job Board: `status: ACTIVE` posts in the worker's own category. Each result includes `hasOffered: boolean`. |
| `GET /api/job-posts/:id` | owning client (full incl. address + offers) / gated worker (public fields, no address) / others `403` | Detail view, access-scoped as described. |
| `POST /api/job-posts/:id/cancel` | owning client, only while `ACTIVE` | Withdraws the post, mirrors `cancelBooking`'s guard style. |

### Offers

| Endpoint | Who | Behavior |
|---|---|---|
| `POST /api/job-posts/:id/offers` | approved, non-suspended, active-subscription worker | Creates a `JobOffer` (`price`, `estimatedMinutes`, `message`). `409` on a duplicate offer from the same worker on the same post. Gets-or-creates the client↔worker `Conversation` and creates a `Message` with `jobOfferId` set. |
| `POST /api/offers/:id/accept` | the job post's client, offer `PENDING` | This offer → `ACCEPTED`; every other offer on the post → `DECLINED`; post → `FILLED`. |
| `POST /api/offers/:id/decline` | the job post's client, offer `PENDING` | This offer → `DECLINED` only; post stays `ACTIVE`. |

### Appointments

| Endpoint | Who | Behavior |
|---|---|---|
| `POST /api/offers/:id/appointment` | the offer's worker, offer must be `ACCEPTED` | Creates an `AppointmentRequest` (`proposedStartTime`/`proposedEndTime` as ISO datetimes, matching `createBookingSchema`'s existing `z.string().datetime()` pattern) + a `Message` with `appointmentRequestId` set. Can be called more than once (renegotiating a time). |
| `POST /api/appointments/:id/confirm` | the job post's client, request `PENDING`, `409` if this offer already has a confirmed appointment | Creates the `Booking` (`clientId`/`workerId` from the offer, `scheduledAt` = `proposedStartTime` directly, `address` from `proposedAddress`, `description` from the job post's title + description, `finalAmount` left `null`). Marks the request `CONFIRMED`. |

## Access Control Summary

- **Admin** is blocked from every endpoint in this feature, consistent with admin already being blocked from conversations entirely.
- **Worker gating** (browsing the Job Board and sending offers) reuses the exact rule already enforced on worker search/profile visibility: `verificationStatus === APPROVED`, not suspended, `subscriptionStatus` in `TRIALING`/`ACTIVE`.
- No suspended-**client** gate is introduced — matches the existing precedent that suspension only affects worker discovery and login, never a client's own in-flight actions.

## Testing

Same conventions as the rest of the backend: Jest + Supertest against the real Neon test database, no mocks (nothing in this feature calls an external service). New `tests/jobPosts.test.ts` covering: creation/validation, Job Board filtering (category + gating + `hasOffered`), detail-view access scoping, cancel guards, offer submission (conversation/message side effects, duplicate rejection, gating), accept (auto-declines others, closes post), decline, appointment-proposal guards, and confirm (creates the `Booking` correctly, blocks double-confirm). Estimated 40–60 new tests, comparable in scale to the original `marketplace-core` plan.

## Implementation Shape

Given the scope, the implementation plan will have multiple tasks rather than the single-task shape recent smaller plans (e.g. chat image messages) had. Rough shape:

1. `JobPost` model + create/browse/detail/cancel endpoints
2. `JobOffer` model + send-offer (with conversation/message side effect) + accept/decline
3. `AppointmentRequest` model + propose/confirm (the bridge into `Booking`)
4. `Message` model extension (`jobOfferId`/`appointmentRequestId`) + inbox/history rendering of both card types, wired across whichever of tasks 1–3 the sending endpoints land in
