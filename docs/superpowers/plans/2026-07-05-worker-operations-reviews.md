# Worker Operations + Reviews Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give workers the ability to accept/decline job requests and mark jobs complete (recording what was actually collected in cash), and let both sides of a completed booking leave a rating/review of each other.

**Architecture:** Extends the existing `Booking` lifecycle (`PENDING → CONFIRMED → COMPLETED`/`CANCELLED`) with two new worker-initiated transitions (accept, decline) and a completion step that records `finalAmount`/`cashConfirmed` on the booking. Adds a new `Review` model with a generic `authorId`/`targetId` shape so either party on a completed booking can review the other, reusing the exact same routes/controllers/services layering as the rest of the backend.

**Tech Stack:** Same as the rest of `backend/` — Express, Prisma (Neon Postgres), Zod, Jest + Supertest against the real database.

## Global Constraints

- No commission, ever — the platform never processes a payment between a client and a worker. `finalAmount`/`cashConfirmed` on `Booking` are a RECORD of what the worker collected in cash directly from the client; no payment gateway or charge is ever created for it.
- US market: currency is always USD (money fields are plain `Decimal`, no currency field needed — matches existing `visitFee`).
- Cash-first UX: the completion endpoint requires an explicit `cashConfirmed: true` acknowledgement that the client paid the worker directly in cash.
- TypeScript `strict: true`.
- All HTTP routes live under `/api` (except `/health`, which is deliberately unprefixed).
- Passwords are never included in API responses.
- Money fields use Prisma `Decimal`, never `Float`.
- Public worker endpoints (`GET /api/workers/search`, `GET /api/workers/profile/:userId`) must never leak `govIdUrl`/`insuranceDocUrl` — always select through the existing `PUBLIC_WORKER_SELECT` allowlist in `src/controllers/workers.controller.ts`, never a bare `findMany`/`findUnique` without `select`.
- Every `prisma.<model>.create()` call that could race under concurrent requests (i.e. protected by a `@@unique` constraint) must be wrapped in try/catch checking `error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002'`, returning 409, and re-throwing any other error — this is the established TOCTOU-safe pattern used by `signup`, `createWorkerProfile`, and `addFavourite`.

---

### Task 1: Worker — List My Jobs

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts` (add `listWorkerJobs`)
- Modify: `backend/src/routes/bookings.routes.ts` (import + route)
- Test: `backend/tests/bookings.test.ts` (add `loginAndGetToken` helper + new describe block)

**Interfaces:**
- Consumes: existing `Booking` model, `requireAuth` middleware, `AuthenticatedRequest` type — all already in the codebase.
- Produces: `GET /api/bookings/worker/mine?status=pending|upcoming|completed` returning `{ bookings: Booking[] }`. Later tasks (2, 3, 4) will add worker-initiated actions on the bookings this endpoint lists.

- [ ] **Step 1: Write the failing test**

Add this helper and describe block to the end of `backend/tests/bookings.test.ts` (the file already imports `request`, `createApp`, `prisma`, and defines `clientEmail`/`workerEmail`/`createClientAndToken`/`createWorkerUserId` — reuse them):

```ts
async function loginAndGetToken(email: string): Promise<string> {
  const res = await request(app).post('/api/auth/login').send({ email, password: 'supersecret123' });
  return res.body.token;
}

describe('GET /api/bookings/worker/mine', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it(
    "lists only the authenticated worker's jobs, filtered by status group",
    async () => {
      const clientToken = await createClientAndToken();
      const workerId = await createWorkerUserId();
      const workerToken = await loginAndGetToken(workerEmail);

      await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          workerId,
          scheduledAt: '2026-08-01T09:00:00.000Z',
          address: '142 Market St',
          description: 'Leak',
        });

      const pending = await request(app)
        .get('/api/bookings/worker/mine?status=pending')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(pending.status).toBe(200);
      expect(pending.body.bookings).toHaveLength(1);

      const upcoming = await request(app)
        .get('/api/bookings/worker/mine?status=upcoming')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(upcoming.status).toBe(200);
      expect(upcoming.body.bookings).toHaveLength(0);

      const completed = await request(app)
        .get('/api/bookings/worker/mine?status=completed')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(completed.status).toBe(200);
      expect(completed.body.bookings).toHaveLength(0);
    },
    15000
  );

  it('does not return another worker\'s jobs', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const outsiderToken = await createClientAndToken();

    const response = await request(app)
      .get('/api/bookings/worker/mine?status=pending')
      .set('Authorization', `Bearer ${outsiderToken}`);

    expect(response.status).toBe(200);
    expect(response.body.bookings).toHaveLength(0);
  }, 15000);
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/bookings.test.ts -t "worker's jobs" -v`
Expected: FAIL with 404 (route `/api/bookings/worker/mine` does not exist yet), since `expect(pending.status).toBe(200)` receives 404.

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/bookings.controller.ts`, add this function immediately after `listMyBookings` (before `getBooking`):

```ts
export async function listWorkerJobs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusParam = req.query.status;
  const statusGroup = statusParam === 'pending' || statusParam === 'completed' ? statusParam : 'upcoming';
  const statuses: BookingStatus[] =
    statusGroup === 'pending' ? ['PENDING'] : statusGroup === 'upcoming' ? ['CONFIRMED'] : ['COMPLETED', 'CANCELLED'];

  const bookings = await prisma.booking.findMany({
    where: { workerId, status: { in: statuses } },
    orderBy: { scheduledAt: statusGroup === 'completed' ? 'desc' : 'asc' },
  });

  res.status(200).json({ bookings });
}
```

In `backend/src/routes/bookings.routes.ts`, update the import and add the route (register it before `/:id` so the two-segment literal path is unambiguous — it already can't collide with the one-segment `/:id` pattern, but keep it grouped with `/mine` for readability):

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
} from '../controllers/bookings.controller';

export const bookingsRouter = Router();

bookingsRouter.post('/', requireAuth, createBooking);
bookingsRouter.get('/mine', requireAuth, listMyBookings);
bookingsRouter.get('/worker/mine', requireAuth, listWorkerJobs);
bookingsRouter.get('/:id', requireAuth, getBooking);
bookingsRouter.post('/:id/cancel', requireAuth, cancelBooking);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: PASS (all describe blocks in the file, including the pre-existing ones)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/bookings.controller.ts backend/src/routes/bookings.routes.ts backend/tests/bookings.test.ts
git commit -m "feat: add worker jobs listing endpoint"
```

---

### Task 2: Worker — Accept a Pending Booking

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts` (add `acceptBooking`)
- Modify: `backend/src/routes/bookings.routes.ts` (import + route)
- Test: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `loginAndGetToken` helper added in Task 1.
- Produces: `POST /api/bookings/:id/accept` returning the updated `Booking` (status `CONFIRMED`). Task 4 (complete) requires a booking to reach `CONFIRMED` via this endpoint first.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/bookings.test.ts`:

```ts
describe('POST /api/bookings/:id/accept', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it('confirms a pending booking for its assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CONFIRMED');
  }, 15000);

  it('rejects accept from a user who is not the assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(403);
  }, 15000);

  it('rejects accepting an already-confirmed booking', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(409);
  }, 15000);
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/bookings.test.ts -t "POST /api/bookings/:id/accept" -v`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/bookings.controller.ts`, add after `listWorkerJobs`:

```ts
export async function acceptBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can accept this booking' });
    return;
  }

  if (booking.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot accept a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CONFIRMED' } });

  res.status(200).json(updated);
}
```

In `backend/src/routes/bookings.routes.ts`, update the import and add the route after `/:id/cancel`:

```ts
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
  acceptBooking,
} from '../controllers/bookings.controller';
```

```ts
bookingsRouter.post('/:id/cancel', requireAuth, cancelBooking);
bookingsRouter.post('/:id/accept', requireAuth, acceptBooking);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/bookings.controller.ts backend/src/routes/bookings.routes.ts backend/tests/bookings.test.ts
git commit -m "feat: add worker accept-booking endpoint"
```

---

### Task 3: Worker — Decline a Pending Booking

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts` (add `declineBooking`)
- Modify: `backend/src/routes/bookings.routes.ts` (import + route)
- Test: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: same helpers as Task 2.
- Produces: `POST /api/bookings/:id/decline` returning the updated `Booking` (status `CANCELLED`).

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/bookings.test.ts`:

```ts
describe('POST /api/bookings/:id/decline', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it('cancels a pending booking when declined by its assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  }, 15000);

  it('rejects decline from a user who is not the assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(403);
  }, 15000);

  it('rejects declining a booking that is already confirmed', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(409);
  }, 15000);
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/bookings.test.ts -t "POST /api/bookings/:id/decline" -v`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/bookings.controller.ts`, add after `acceptBooking`:

```ts
export async function declineBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can decline this booking' });
    return;
  }

  if (booking.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot decline a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CANCELLED' } });

  res.status(200).json(updated);
}
```

In `backend/src/routes/bookings.routes.ts`, update the import and add the route:

```ts
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
  acceptBooking,
  declineBooking,
} from '../controllers/bookings.controller';
```

```ts
bookingsRouter.post('/:id/accept', requireAuth, acceptBooking);
bookingsRouter.post('/:id/decline', requireAuth, declineBooking);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/bookings.controller.ts backend/src/routes/bookings.routes.ts backend/tests/bookings.test.ts
git commit -m "feat: add worker decline-booking endpoint"
```

---

### Task 4: Worker — Complete a Booking (log cash collected)

**Files:**
- Modify: `backend/prisma/schema.prisma` (add `finalAmount`/`cashConfirmed` to `Booking`)
- Create: `backend/prisma/migrations/<timestamp>_add_booking_completion_fields/` (generated by `prisma migrate dev`)
- Modify: `backend/src/controllers/bookings.controller.ts` (add `completeBooking`)
- Modify: `backend/src/routes/bookings.routes.ts` (import + route)
- Test: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `acceptBooking` from Task 2 (tests need a `CONFIRMED` booking before completing it).
- Produces: `POST /api/bookings/:id/complete` returning the updated `Booking` with `status: 'COMPLETED'`, `finalAmount: Decimal`, `cashConfirmed: true`. Tasks 5 and 7 require a `COMPLETED` booking to exist before a review can be submitted or an aggregate rating computed.

- [ ] **Step 1: Update the schema**

In `backend/prisma/schema.prisma`, modify the `Booking` model to add two fields after `photoUrl`:

```prisma
model Booking {
  id            String        @id @default(uuid())
  clientId      String
  client        User          @relation("ClientBookings", fields: [clientId], references: [id])
  workerId      String
  worker        User          @relation("WorkerBookings", fields: [workerId], references: [id])
  scheduledAt   DateTime
  address       String
  description   String
  photoUrl      String?
  finalAmount   Decimal?      @db.Decimal(10, 2)
  cashConfirmed Boolean       @default(false)
  status        BookingStatus @default(PENDING)
  createdAt     DateTime      @default(now())
  updatedAt     DateTime      @updatedAt

  @@index([clientId])
  @@index([workerId])
  @@map("bookings")
}
```

- [ ] **Step 2: Run the migration**

Run: `cd backend && npx prisma migrate dev --name add_booking_completion_fields`
Expected: Prisma creates a new folder under `prisma/migrations/`, applies it, and prints "Your database is now in sync with your schema."

- [ ] **Step 3: Write the failing test**

Add to the end of `backend/tests/bookings.test.ts`:

```ts
describe('POST /api/bookings/:id/complete', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  async function createConfirmedBooking(): Promise<{ bookingId: string; workerToken: string; clientToken: string }> {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    return { bookingId: created.body.id, workerToken, clientToken };
  }

  it('completes a confirmed booking and records the amount collected', async () => {
    const { bookingId, workerToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('COMPLETED');
    expect(Number(response.body.finalAmount)).toBe(170);
    expect(response.body.cashConfirmed).toBe(true);
  }, 15000);

  it('rejects completion when cashConfirmed is false', async () => {
    const { bookingId, workerToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: false });

    expect(response.status).toBe(400);
  }, 15000);

  it('rejects completion from a user who is not the assigned worker', async () => {
    const { bookingId, clientToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(403);
  }, 15000);

  it('rejects completing a booking that is still pending', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(409);
  }, 15000);
});
```

- [ ] **Step 4: Run test to verify it fails**

Run: `cd backend && npx jest tests/bookings.test.ts -t "POST /api/bookings/:id/complete" -v`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 5: Write minimal implementation**

In `backend/src/controllers/bookings.controller.ts`, add this schema near the top (next to `createBookingSchema`):

```ts
const completeBookingSchema = z.object({
  finalAmount: z.number().positive(),
  cashConfirmed: z.boolean(),
});
```

Add this function after `declineBooking`:

```ts
export async function completeBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = completeBookingSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { finalAmount, cashConfirmed } = parseResult.data;

  if (!cashConfirmed) {
    res.status(400).json({ error: 'Cash payment must be confirmed to complete a job' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can complete this booking' });
    return;
  }

  if (booking.status !== 'CONFIRMED') {
    res.status(409).json({ error: `Cannot complete a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'COMPLETED', finalAmount, cashConfirmed },
  });

  res.status(200).json(updated);
}
```

In `backend/src/routes/bookings.routes.ts`, update the import and add the route:

```ts
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
  acceptBooking,
  declineBooking,
  completeBooking,
} from '../controllers/bookings.controller';
```

```ts
bookingsRouter.post('/:id/decline', requireAuth, declineBooking);
bookingsRouter.post('/:id/complete', requireAuth, completeBooking);
```

- [ ] **Step 6: Run test to verify it passes**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/bookings.controller.ts backend/src/routes/bookings.routes.ts backend/tests/bookings.test.ts
git commit -m "feat: add worker complete-booking endpoint with cash-collected tracking"
```

---

### Task 5: Review Model + Submit a Review

**Files:**
- Modify: `backend/prisma/schema.prisma` (add `Review` model + back-relations on `User` and `Booking`)
- Create: `backend/prisma/migrations/<timestamp>_add_reviews/` (generated by `prisma migrate dev`)
- Create: `backend/src/controllers/reviews.controller.ts` (`submitReview`)
- Modify: `backend/src/routes/bookings.routes.ts` (import + route)
- Create: `backend/tests/reviews.test.ts`

**Interfaces:**
- Consumes: `acceptBooking` (Task 2) and `completeBooking` (Task 4) to drive a booking to `COMPLETED` before reviewing it.
- Produces: `POST /api/bookings/:id/review` returning the created `Review` (`{ id, bookingId, authorId, targetId, rating, tags, comment, createdAt }`). Task 6 (`listWorkerReviews`) and Task 7 (aggregate rating) both query the `Review` table this task creates.

**IMPORTANT — Prisma relation-splitting bug to avoid:** add the `Review` model AND both of its `User` back-relations (`reviewsWritten`, `reviewsReceived`) AND its `Booking` back-relation (`reviews`) together in this one step. Splitting them across tasks/migrations breaks `prisma migrate dev` schema validation (a `@relation` naming a field that doesn't exist yet on the other side).

- [ ] **Step 1: Update the schema**

In `backend/prisma/schema.prisma`, modify `User` to add two fields at the end of its relation block (after `favourites`):

```prisma
model User {
  id            String    @id @default(uuid())
  email         String    @unique
  passwordHash  String
  fullName      String
  phone         String?   @unique
  phoneVerified Boolean   @default(false)
  role          UserRole  @default(CLIENT)
  avatarUrl     String?
  createdAt     DateTime  @default(now())
  updatedAt     DateTime  @updatedAt

  workerProfile    WorkerProfile?
  bookingsAsClient Booking[]      @relation("ClientBookings")
  bookingsAsWorker Booking[]      @relation("WorkerBookings")
  favourites       Favourite[]
  reviewsWritten   Review[]       @relation("ReviewsWritten")
  reviewsReceived  Review[]       @relation("ReviewsReceived")

  @@map("users")
}
```

Modify `Booking` to add a back-relation (after `cashConfirmed`, before `status` is fine, but simplest is right after the existing fields):

```prisma
model Booking {
  id            String        @id @default(uuid())
  clientId      String
  client        User          @relation("ClientBookings", fields: [clientId], references: [id])
  workerId      String
  worker        User          @relation("WorkerBookings", fields: [workerId], references: [id])
  scheduledAt   DateTime
  address       String
  description   String
  photoUrl      String?
  finalAmount   Decimal?      @db.Decimal(10, 2)
  cashConfirmed Boolean       @default(false)
  status        BookingStatus @default(PENDING)
  createdAt     DateTime      @default(now())
  updatedAt     DateTime      @updatedAt

  reviews Review[]

  @@index([clientId])
  @@index([workerId])
  @@map("bookings")
}
```

Add a new `Review` model at the end of the file (after `Favourite`):

```prisma
model Review {
  id        String   @id @default(uuid())
  bookingId String
  booking   Booking  @relation(fields: [bookingId], references: [id], onDelete: Cascade)
  authorId  String
  author    User     @relation("ReviewsWritten", fields: [authorId], references: [id], onDelete: Cascade)
  targetId  String
  target    User     @relation("ReviewsReceived", fields: [targetId], references: [id], onDelete: Cascade)
  rating    Int
  tags      String[]
  comment   String?
  createdAt DateTime @default(now())

  @@unique([bookingId, authorId])
  @@index([targetId])
  @@map("reviews")
}
```

- [ ] **Step 2: Run the migration**

Run: `cd backend && npx prisma migrate dev --name add_reviews`
Expected: Prisma creates a new folder under `prisma/migrations/`, applies it, and prints "Your database is now in sync with your schema."

- [ ] **Step 3: Write the failing test**

Create `backend/tests/reviews.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'review-client@example.com';
const workerEmail = 'review-worker@example.com';
const outsiderEmail = 'review-outsider@example.com';

async function loginAndGetToken(email: string): Promise<string> {
  const res = await request(app).post('/api/auth/login').send({ email, password: 'supersecret123' });
  return res.body.token;
}

async function createCompletedBooking(): Promise<{ bookingId: string; clientToken: string; workerToken: string; workerId: string }> {
  const clientSignup = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Review Client',
  });
  const clientToken = clientSignup.body.token;

  const workerSignup = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Review Worker',
  });
  const workerId = workerSignup.body.user.id;
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerSignup.body.token}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  const workerToken = await loginAndGetToken(workerEmail);

  const created = await request(app)
    .post('/api/bookings')
    .set('Authorization', `Bearer ${clientToken}`)
    .send({
      workerId,
      scheduledAt: '2026-08-01T09:00:00.000Z',
      address: '142 Market St',
      description: 'Leak',
    });

  await request(app)
    .post(`/api/bookings/${created.body.id}/accept`)
    .set('Authorization', `Bearer ${workerToken}`);

  await request(app)
    .post(`/api/bookings/${created.body.id}/complete`)
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ finalAmount: 170, cashConfirmed: true });

  return { bookingId: created.body.id, clientToken, workerToken, workerId };
}

async function cleanup(): Promise<void> {
  await prisma.review.deleteMany({ where: { booking: { client: { email: clientEmail } } } });
  await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
  await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail, outsiderEmail] } } });
}

describe('POST /api/bookings/:id/review', () => {
  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lets the client review the worker on a completed booking', async () => {
    const { bookingId, clientToken, workerId } = await createCompletedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5, tags: ['On time', 'Professional'], comment: 'Great job!' });

    expect(response.status).toBe(201);
    expect(response.body.rating).toBe(5);
    expect(response.body.targetId).toBe(workerId);
  }, 15000);

  it('lets the worker review the client on the same completed booking', async () => {
    const { bookingId, workerToken, clientToken } = await createCompletedBooking();

    const clientMe = await request(app).get('/api/users/me').set('Authorization', `Bearer ${clientToken}`);

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    expect(response.status).toBe(201);
    expect(response.body.targetId).toBe(clientMe.body.id);
  }, 15000);

  it('rejects a second review from the same author on the same booking', async () => {
    const { bookingId, clientToken } = await createCompletedBooking();

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5 });

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 3 });

    expect(response.status).toBe(409);
  }, 15000);

  it('rejects a review from a user who is not on the booking', async () => {
    const { bookingId } = await createCompletedBooking();

    const outsiderSignup = await request(app).post('/api/auth/signup').send({
      email: outsiderEmail,
      password: 'supersecret123',
      fullName: 'Outsider',
    });

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${outsiderSignup.body.token}`)
      .send({ rating: 5 });

    expect(response.status).toBe(403);
  }, 15000);

  it('rejects a review on a booking that is not completed', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Review Client',
    });
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Review Worker',
    });
    const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({
        workerId: workerSignup.body.user.id,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/review`)
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({ rating: 5 });

    expect(response.status).toBe(409);
  }, 15000);

  it('rejects an invalid rating', async () => {
    const { bookingId, clientToken } = await createCompletedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 6 });

    expect(response.status).toBe(400);
  }, 15000);
});
```

This test calls `GET /api/users/me`, which already exists from the backend-foundation plan (`src/routes/users.routes.ts` / `src/controllers/users.controller.ts`) — it is not new.

- [ ] **Step 4: Run test to verify it fails**

Run: `cd backend && npx jest tests/reviews.test.ts -v`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 5: Write minimal implementation**

Create `backend/src/controllers/reviews.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const submitReviewSchema = z.object({
  rating: z.number().int().min(1).max(5),
  tags: z.array(z.string().min(1).max(30)).max(5).optional().default([]),
  comment: z.string().max(1000).optional(),
});

export async function submitReview(req: AuthenticatedRequest, res: Response): Promise<void> {
  const authorId = req.user?.userId;
  if (!authorId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = submitReviewSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: bookingId } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id: bookingId } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== authorId && booking.workerId !== authorId) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  if (booking.status !== 'COMPLETED') {
    res.status(409).json({ error: 'You can only review a completed booking' });
    return;
  }

  const targetId = booking.clientId === authorId ? booking.workerId : booking.clientId;
  const { rating, tags, comment } = parseResult.data;

  try {
    const review = await prisma.review.create({
      data: { bookingId, authorId, targetId, rating, tags, comment },
    });
    res.status(201).json(review);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'You have already reviewed this booking' });
      return;
    }
    throw error;
  }
}
```

In `backend/src/routes/bookings.routes.ts`, update the import and add the route:

```ts
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
  acceptBooking,
  declineBooking,
  completeBooking,
} from '../controllers/bookings.controller';
import { submitReview } from '../controllers/reviews.controller';
```

```ts
bookingsRouter.post('/:id/complete', requireAuth, completeBooking);
bookingsRouter.post('/:id/review', requireAuth, submitReview);
```

- [ ] **Step 6: Run test to verify it passes**

Run: `cd backend && npx jest tests/reviews.test.ts -v`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/reviews.controller.ts backend/src/routes/bookings.routes.ts backend/tests/reviews.test.ts
git commit -m "feat: add bidirectional booking reviews"
```

---

### Task 6: List Reviews for a Worker (public)

**Files:**
- Modify: `backend/src/controllers/reviews.controller.ts` (add `listWorkerReviews`)
- Modify: `backend/src/routes/workers.routes.ts` (import + route)
- Test: `backend/tests/reviews.test.ts`

**Interfaces:**
- Consumes: `Review` model and `submitReview` from Task 5.
- Produces: `GET /api/workers/:workerId/reviews` (public, no auth) returning `{ reviews: Array<{ id, rating, tags, comment, createdAt, author: { fullName } }>, page, limit }`.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/reviews.test.ts`:

```ts
describe('GET /api/workers/:workerId/reviews', () => {
  afterEach(cleanup);

  it('lists only reviews where the worker is the target, not ones the worker wrote', async () => {
    const { bookingId, clientToken, workerToken, workerId } = await createCompletedBooking();

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5, tags: ['On time'], comment: 'Great job!' });

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    const response = await request(app).get(`/api/workers/${workerId}/reviews`);

    expect(response.status).toBe(200);
    expect(response.body.reviews).toHaveLength(1);
    expect(response.body.reviews[0].rating).toBe(5);
    expect(response.body.reviews[0].author.fullName).toBe('Review Client');
  }, 15000);

  it('returns an empty list for a worker with no reviews', async () => {
    const response = await request(app).get('/api/workers/00000000-0000-0000-0000-000000000000/reviews');

    expect(response.status).toBe(200);
    expect(response.body.reviews).toEqual([]);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/reviews.test.ts -t "GET /api/workers/:workerId/reviews" -v`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/reviews.controller.ts`, update the import at the top to include `Request`:

```ts
import { Request, Response } from 'express';
```

Add this function at the end of the file:

```ts
export async function listWorkerReviews(req: Request, res: Response): Promise<void> {
  const { workerId } = req.params;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const reviews = await prisma.review.findMany({
    where: { targetId: workerId },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      rating: true,
      tags: true,
      comment: true,
      createdAt: true,
      author: { select: { fullName: true } },
    },
  });

  res.status(200).json({ reviews, page, limit });
}
```

In `backend/src/routes/workers.routes.ts`, update the import and add the route at the end:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { createWorkerProfile, getWorkerProfile, searchWorkers } from '../controllers/workers.controller';
import { listWorkerReviews } from '../controllers/reviews.controller';

export const workersRouter = Router();

workersRouter.get('/search', searchWorkers);
workersRouter.post('/profile', requireAuth, createWorkerProfile);
workersRouter.get('/profile/:userId', getWorkerProfile);
workersRouter.get('/:workerId/reviews', listWorkerReviews);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/reviews.test.ts -v`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/reviews.controller.ts backend/src/routes/workers.routes.ts backend/tests/reviews.test.ts
git commit -m "feat: add public endpoint to list a worker's reviews"
```

---

### Task 7: Worker Profile — Expose Aggregate Rating

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts` (`getWorkerProfile`, `searchWorkers`)
- Test: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `Review` model from Task 5.
- Produces: `GET /api/workers/profile/:userId` and `GET /api/workers/search` responses now also include `avgRating: number | null` and `reviewCount: number` per worker.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/workers.test.ts`:

```ts
describe('Worker profile aggregate rating', () => {
  const ratingClientEmail = 'rating-client@example.com';
  const ratingWorkerEmail = 'rating-worker@example.com';

  async function loginAndGetToken(loginEmail: string): Promise<string> {
    const res = await request(app).post('/api/auth/login').send({ email: loginEmail, password: 'supersecret123' });
    return res.body.token;
  }

  afterEach(async () => {
    await prisma.review.deleteMany({ where: { booking: { client: { email: ratingClientEmail } } } });
    await prisma.booking.deleteMany({ where: { client: { email: ratingClientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [ratingClientEmail, ratingWorkerEmail] } } });
  });

  it('includes avgRating and reviewCount on a reviewed worker profile', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: ratingClientEmail,
      password: 'supersecret123',
      fullName: 'Rating Client',
    });
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: ratingWorkerEmail,
      password: 'supersecret123',
      fullName: 'Rating Worker',
    });
    const workerId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const workerToken = await loginAndGetToken(ratingWorkerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    await request(app)
      .post(`/api/bookings/${created.body.id}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    await request(app)
      .post(`/api/bookings/${created.body.id}/review`)
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({ rating: 5 });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerId}`);
    expect(profileResponse.status).toBe(200);
    expect(profileResponse.body.avgRating).toBe(5);
    expect(profileResponse.body.reviewCount).toBe(1);

    const searchResponse = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
    const searchedWorker = searchResponse.body.workers.find((w: { userId: string }) => w.userId === workerId);
    expect(searchedWorker.avgRating).toBe(5);
    expect(searchedWorker.reviewCount).toBe(1);
  }, 15000);

  it('returns null avgRating and 0 reviewCount for a worker with no reviews', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: ratingWorkerEmail,
      password: 'supersecret123',
      fullName: 'Rating Worker',
    });
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerSignup.body.user.id}`);
    expect(profileResponse.status).toBe(200);
    expect(profileResponse.body.avgRating).toBeNull();
    expect(profileResponse.body.reviewCount).toBe(0);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/workers.test.ts -t "aggregate rating" -v`
Expected: FAIL — `avgRating`/`reviewCount` are `undefined` on the response body.

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/workers.controller.ts`, replace `getWorkerProfile` with:

```ts
export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: PUBLIC_WORKER_SELECT,
  });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: userId },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...profile,
    avgRating: ratingAgg._avg.rating,
    reviewCount: ratingAgg._count.rating,
  });
}
```

Replace `searchWorkers` with:

```ts
export async function searchWorkers(req: Request, res: Response): Promise<void> {
  const categoryId = typeof req.query.categoryId === 'string' ? req.query.categoryId : undefined;
  const q = typeof req.query.q === 'string' ? req.query.q : undefined;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where = {
    ...(categoryId ? { categoryId } : {}),
    ...(q
      ? {
          OR: [
            { trade: { contains: q, mode: 'insensitive' as const } },
            { bio: { contains: q, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const workers = await prisma.workerProfile.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: PUBLIC_WORKER_SELECT,
  });

  const workerUserIds = workers.map((w) => w.userId);
  const ratingGroups =
    workerUserIds.length > 0
      ? await prisma.review.groupBy({
          by: ['targetId'],
          where: { targetId: { in: workerUserIds } },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];

  const ratingByUserId = new Map(ratingGroups.map((g) => [g.targetId, g]));

  const workersWithRatings = workers.map((worker) => {
    const rating = ratingByUserId.get(worker.userId);
    return {
      ...worker,
      avgRating: rating?._avg.rating ?? null,
      reviewCount: rating?._count.rating ?? 0,
    };
  });

  res.status(200).json({ workers: workersWithRatings, page, limit });
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/workers.test.ts -v`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/workers.controller.ts backend/tests/workers.test.ts
git commit -m "feat: expose aggregate rating on worker profile endpoints"
```

---

## Final Verification

After all 7 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (existing 38 + new ones from this plan) to pass.
2. Run `npx prisma migrate status` — expect "Database schema is up to date!".
3. Confirm no plaintext money fields were introduced (`grep -n "Float" backend/prisma/schema.prisma` should show no matches for money fields).
4. Confirm `PUBLIC_WORKER_SELECT` is still the only path public worker endpoints use to read `WorkerProfile` (no new bare `findMany`/`findUnique` on `workerProfile` without `select`).
