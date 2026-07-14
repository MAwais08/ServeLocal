# Marketplace Core Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let clients browse categories, find and book workers, manage their bookings, and save favourites — the core client-side marketplace loop, on top of the existing auth + worker-profile backend foundation.

**Architecture:** Same layered structure as the foundation plan (`routes` → `controllers` → `services` → `prisma`). Two new domain models (`Category`, `Booking`, `Favourite`) are added to the existing Prisma schema. All new endpoints reuse `requireAuth`/`AuthenticatedRequest` from the foundation.

**Tech Stack:** Same as the foundation plan — TypeScript, Express, Prisma + PostgreSQL (Neon), Zod, Jest + Supertest. No new external services.

## Global Constraints

(Same as the foundation plan — copied forward because they still bind this plan)

- Zero-commission business model: this backend NEVER processes client→worker payments. Bookings carry an `address`/`description`/`scheduledAt` — no price, no payment fields, no Stripe.
- US market: currency is USD where money appears at all (it doesn't, in this plan).
- TypeScript `strict: true` — no implicit `any`.
- All HTTP routes are mounted under `/api`.
- Solo developer — tasks are sequential, each one commit, no parallel-only steps.

## Scope Note

This plan covers CLIENT-side actions only: browse, book, view/cancel bookings, favourite workers. WORKER-side actions (accept/decline a booking, mark a job complete) and Reviews (which require a completed booking to exist) are deferred to the next plan — reviewing a booking that nothing in this codebase can yet mark COMPLETED would be untestable, so it doesn't belong here.

---

## Setup Prerequisites (do once, before Task 1)

None beyond what the foundation plan already set up. `backend/.env` already has a working `DATABASE_URL` and `JWT_SECRET`.

---

### Task 1: Category Model + Seed Data + List Endpoint

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Create: `backend/prisma/seed.ts`
- Modify: `backend/package.json` (add `prisma.seed` config)
- Create: `backend/src/controllers/categories.controller.ts`
- Create: `backend/src/routes/categories.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/categories.test.ts`

**Interfaces:**
- Consumes: `prisma` (from the foundation plan's `src/lib/prisma.ts`).
- Produces: `Category` Prisma model. Produces `categoriesRouter` mounted at `/api/categories`. Task 2 consumes the `Category` model directly via Prisma.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/categories.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';

const app = createApp();

describe('GET /api/categories', () => {
  it('returns categories grouped by group name', async () => {
    const response = await request(app).get('/api/categories');

    expect(response.status).toBe(200);
    expect(Array.isArray(response.body.groups)).toBe(true);

    const homeRepair = response.body.groups.find((g: { group: string }) => g.group === 'Home Repair');
    expect(homeRepair).toBeDefined();
    expect(homeRepair.categories.length).toBeGreaterThan(0);

    const plumbing = homeRepair.categories.find((c: { name: string }) => c.name === 'Plumbing');
    expect(plumbing).toBeDefined();
    expect(plumbing.icon).toBe('🔧');
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/categories.test.ts`
Expected: FAIL with 404 (route doesn't exist) or a Prisma error if the table doesn't exist yet.

- [ ] **Step 3: Add the schema, migrate, and seed**

Modify `backend/prisma/schema.prisma` — add this model anywhere after the existing models:

```prisma
model Category {
  id        String   @id @default(uuid())
  name      String   @unique
  group     String
  icon      String
  sortOrder Int      @default(0)
  createdAt DateTime @default(now())

  @@map("categories")
}
```

Note: this model has no relation to `WorkerProfile` yet — Task 2 adds the `categoryId`/`category` fields to `WorkerProfile` and, at the same time, the matching `workerProfiles WorkerProfile[]` back-relation on `Category`. Prisma requires both sides of a relation to exist together; adding one side now and the other later would fail schema validation on `npx prisma migrate dev` in this task.

Run:
```
npx prisma migrate dev --name add_category
```
Expected: creates the migration and the `categories` table (this table is brand new, so there's no existing-row-default prompt).

Create `backend/prisma/seed.ts`:

```ts
import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

const CATEGORIES: Array<{ name: string; group: string; icon: string; sortOrder: number }> = [
  { name: 'Plumbing', group: 'Home Repair', icon: '🔧', sortOrder: 0 },
  { name: 'Electrical', group: 'Home Repair', icon: '⚡', sortOrder: 1 },
  { name: 'Carpentry', group: 'Home Repair', icon: '🪚', sortOrder: 2 },
  { name: 'AC Repair', group: 'Home Repair', icon: '❄️', sortOrder: 3 },
  { name: 'Painting', group: 'Home Repair', icon: '🎨', sortOrder: 4 },
  { name: 'Cleaning', group: 'Home Care', icon: '🧴', sortOrder: 5 },
  { name: 'Lawn Care', group: 'Home Care', icon: '🌿', sortOrder: 6 },
  { name: 'Pest Control', group: 'Home Care', icon: '🐜', sortOrder: 7 },
  { name: 'Moving', group: 'Home Care', icon: '📦', sortOrder: 8 },
  { name: 'Pet Grooming', group: 'Personal & Auto', icon: '🐩', sortOrder: 9 },
  { name: 'Car Mechanic', group: 'Personal & Auto', icon: '🚗', sortOrder: 10 },
  { name: 'Tutoring', group: 'Learning', icon: '📚', sortOrder: 11 },
];

async function main(): Promise<void> {
  for (const category of CATEGORIES) {
    await prisma.category.upsert({
      where: { name: category.name },
      update: category,
      create: category,
    });
  }
  console.log(`Seeded ${CATEGORIES.length} categories.`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
```

Modify `backend/package.json` — add this top-level key (a sibling of `"scripts"` and `"dependencies"`):

```json
"prisma": {
  "seed": "ts-node prisma/seed.ts"
}
```

Run:
```
npx prisma db seed
```
Expected: "Seeded 12 categories."

- [ ] **Step 4: Implement the list endpoint**

Create `backend/src/controllers/categories.controller.ts`:

```ts
import { Request, Response } from 'express';
import { prisma } from '../lib/prisma';

export async function listCategories(_req: Request, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({ orderBy: { sortOrder: 'asc' } });

  const groupOrder: string[] = [];
  const byGroup = new Map<string, Array<{ id: string; name: string; icon: string }>>();

  for (const category of categories) {
    if (!byGroup.has(category.group)) {
      byGroup.set(category.group, []);
      groupOrder.push(category.group);
    }
    byGroup.get(category.group)!.push({ id: category.id, name: category.name, icon: category.icon });
  }

  const groups = groupOrder.map((group) => ({ group, categories: byGroup.get(group)! }));

  res.status(200).json({ groups });
}
```

Create `backend/src/routes/categories.routes.ts`:

```ts
import { Router } from 'express';
import { listCategories } from '../controllers/categories.controller';

export const categoriesRouter = Router();

categoriesRouter.get('/', listCategories);
```

Modify `backend/src/app.ts` — add the import and mount line (alongside the other three `app.use(...)` mounts):

```ts
import { categoriesRouter } from './routes/categories.routes';
// ...
app.use('/api/categories', categoriesRouter);
```

- [ ] **Step 5: Run test to verify it passes**

Run: `npx jest tests/categories.test.ts`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add prisma/schema.prisma prisma/seed.ts prisma/migrations package.json package-lock.json src/controllers/categories.controller.ts src/routes/categories.routes.ts src/app.ts tests/categories.test.ts
git commit -m "feat: add category model, seed data, and list endpoint"
```

---

### Task 2: Link Worker Profile to Category

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `Category` model (Task 1).
- Produces: `WorkerProfile.categoryId` — Task 6 (worker search) filters on this field.

- [ ] **Step 1: Write the failing test**

Modify `backend/tests/workers.test.ts` — every existing `POST /api/workers/profile` call in this file currently sends a body like `{ trade: 'Master Plumber', visitFee: 75, serviceArea: '...' }`. Add a `categoryId` to each of these bodies. First, add this helper near the top of the file (after the `const app = createApp();` line) and use it everywhere a worker profile is created in a test:

```ts
import { prisma } from '../src/lib/prisma';

async function getPlumbingCategoryId(): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  return category.id;
}
```

Then update every `.send({ trade: ..., visitFee: ..., ... })` call in this file to include `categoryId: await getPlumbingCategoryId()` as one of the fields (call `getPlumbingCategoryId()` once per test and reuse the variable if a test creates multiple profiles).

Also add one new test to the existing `describe('Worker profile endpoints', ...)` block:

```ts
it('rejects a profile with a nonexistent categoryId', async () => {
  const response = await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ trade: 'Master Plumber', visitFee: 75, categoryId: '00000000-0000-0000-0000-000000000000' });

  expect(response.status).toBe(400);
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/workers.test.ts`
Expected: FAIL — existing tests now fail because `categoryId` isn't a recognized field yet (Zod's schema doesn't require it, so it's just ignored, and the new nonexistent-category test fails because there's no validation for it at all, so it returns 201 instead of 400).

- [ ] **Step 3: Add the schema field and validation**

Modify `backend/prisma/schema.prisma` in two places — this relation needs both sides added in the same migration, or Prisma's schema validator rejects it.

First, the `WorkerProfile` model (insert the `categoryId`/`category` lines near the `trade` field):

```prisma
model WorkerProfile {
  id                 String             @id @default(uuid())
  userId             String             @unique
  user               User               @relation(fields: [userId], references: [id], onDelete: Cascade)
  categoryId         String
  category           Category           @relation(fields: [categoryId], references: [id])
  trade              String
  bio                String?
  serviceArea        String?
  visitFee           Decimal            @db.Decimal(10, 2)
  verificationStatus VerificationStatus @default(UNSUBMITTED)
  govIdUrl           String?
  insuranceDocUrl    String?
  createdAt          DateTime           @default(now())
  updatedAt          DateTime           @updatedAt

  @@map("worker_profiles")
}
```

Second, the `Category` model (add the back-relation Task 1 deliberately left out):

```prisma
model Category {
  id        String   @id @default(uuid())
  name      String   @unique
  group     String
  icon      String
  sortOrder Int      @default(0)
  createdAt DateTime @default(now())

  workerProfiles WorkerProfile[]

  @@map("categories")
}
```

Before migrating: check whether `worker_profiles` has any existing rows (from manual testing) that would block adding a required column:
```
npx prisma studio
```
If the table has rows, delete them (they're test/dev data, not production data) before migrating. Then run:
```
npx prisma migrate dev --name link_worker_profile_to_category
```
Expected: migration succeeds (empty table, or you cleared it first).

Modify `backend/src/controllers/workers.controller.ts` — update the Zod schema to require and validate `categoryId`:

```ts
const createWorkerProfileSchema = z.object({
  categoryId: z.string().uuid(),
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive(),
});
```

In `createWorkerProfile`, after the Zod parse succeeds and before the `findUnique` duplicate-profile check, add a category-existence check:

```ts
const category = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
if (!category) {
  res.status(400).json({ error: 'categoryId does not match an existing category' });
  return;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/workers.test.ts`
Expected: PASS (all existing tests plus the new one)

- [ ] **Step 5: Commit**

```bash
git add prisma/schema.prisma prisma/migrations src/controllers/workers.controller.ts tests/workers.test.ts
git commit -m "feat: require and validate categoryId on worker profile creation"
```

---

### Task 3: Booking Model + Create Booking Endpoint

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Create: `backend/src/controllers/bookings.controller.ts`
- Create: `backend/src/routes/bookings.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `requireAuth`, `AuthenticatedRequest` (foundation plan), `prisma`.
- Produces: `Booking` Prisma model, `bookingsRouter` mounted at `/api/bookings`. Task 4 and Task 5 add more routes to this same router.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/bookings.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'booking-client@example.com';
const workerEmail = 'booking-worker@example.com';

async function createClientAndToken(): Promise<string> {
  const res = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Booking Client',
  });
  return res.body.token;
}

async function createWorkerUserId(): Promise<string> {
  const signupRes = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Booking Worker',
  });
  const workerToken = signupRes.body.token;
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  return signupRes.body.user.id;
}

describe('POST /api/bookings', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a booking for the authenticated client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(201);
    expect(response.body.status).toBe('PENDING');
    expect(response.body.workerId).toBe(workerId);
  });

  it('rejects booking a workerId that has no worker profile', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId: '00000000-0000-0000-0000-000000000000',
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(404);
  });

  it('rejects invalid input', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId: 'not-a-uuid', scheduledAt: 'not-a-date', address: '', description: '' });

    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/bookings.test.ts`
Expected: FAIL with 404 (route doesn't exist)

- [ ] **Step 3: Implement the schema and endpoint**

Modify `backend/prisma/schema.prisma` — add this enum and model:

```prisma
enum BookingStatus {
  PENDING
  CONFIRMED
  COMPLETED
  CANCELLED
}

model Booking {
  id          String        @id @default(uuid())
  clientId    String
  client      User          @relation("ClientBookings", fields: [clientId], references: [id])
  workerId    String
  worker      User          @relation("WorkerBookings", fields: [workerId], references: [id])
  scheduledAt DateTime
  address     String
  description String
  photoUrl    String?
  status      BookingStatus @default(PENDING)
  createdAt   DateTime      @default(now())
  updatedAt   DateTime      @updatedAt

  @@index([clientId])
  @@index([workerId])
  @@map("bookings")
}
```

Modify the `User` model — add these two back-relations (Prisma requires both sides of a named relation to be declared). Add them inside the existing `User` model, near the existing `workerProfile` relation line:

```prisma
  bookingsAsClient Booking[] @relation("ClientBookings")
  bookingsAsWorker Booking[] @relation("WorkerBookings")
```

Run:
```
npx prisma migrate dev --name add_booking
```
Expected: creates the `bookings` table and the `BookingStatus` enum.

Create `backend/src/controllers/bookings.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const createBookingSchema = z.object({
  workerId: z.string().uuid(),
  scheduledAt: z.string().datetime(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().url().optional(),
});

export async function createBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = createBookingSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { workerId, scheduledAt, address, description, photoUrl } = parseResult.data;

  const workerProfile = await prisma.workerProfile.findUnique({ where: { userId: workerId } });
  if (!workerProfile) {
    res.status(404).json({ error: 'No worker profile found for this workerId' });
    return;
  }

  const booking = await prisma.booking.create({
    data: {
      clientId,
      workerId,
      scheduledAt: new Date(scheduledAt),
      address,
      description,
      photoUrl,
    },
  });

  res.status(201).json(booking);
}
```

Create `backend/src/routes/bookings.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { createBooking } from '../controllers/bookings.controller';

export const bookingsRouter = Router();

bookingsRouter.post('/', requireAuth, createBooking);
```

Modify `backend/src/app.ts` — add the import and mount line:

```ts
import { bookingsRouter } from './routes/bookings.routes';
// ...
app.use('/api/bookings', bookingsRouter);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/bookings.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add prisma/schema.prisma prisma/migrations src/controllers/bookings.controller.ts src/routes/bookings.routes.ts src/app.ts tests/bookings.test.ts
git commit -m "feat: add booking model and create-booking endpoint"
```

---

### Task 4: List My Bookings + Get Booking Detail

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts`
- Modify: `backend/src/routes/bookings.routes.ts`
- Modify: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `Booking` model, `requireAuth` (Task 3).
- Produces: nothing new for later tasks in this plan.

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/bookings.test.ts` (new `describe` blocks after the existing one):

```ts
describe('GET /api/bookings/mine', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it('lists only the authenticated client\'s bookings, filtered by status group', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const upcoming = await request(app)
      .get('/api/bookings/mine?status=upcoming')
      .set('Authorization', `Bearer ${token}`);

    expect(upcoming.status).toBe(200);
    expect(upcoming.body.bookings).toHaveLength(1);

    const past = await request(app)
      .get('/api/bookings/mine?status=past')
      .set('Authorization', `Bearer ${token}`);

    expect(past.status).toBe(200);
    expect(past.body.bookings).toHaveLength(0);
  });
});

describe('GET /api/bookings/:id', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it('returns the booking to its own client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .get(`/api/bookings/${created.body.id}`)
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.id).toBe(created.body.id);
  });

  it('rejects a request from a user who is neither the client nor the worker', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const outsiderSignup = await request(app).post('/api/auth/signup').send({
      email: 'booking-outsider@example.com',
      password: 'supersecret123',
      fullName: 'Outsider',
    });

    const response = await request(app)
      .get(`/api/bookings/${created.body.id}`)
      .set('Authorization', `Bearer ${outsiderSignup.body.token}`);

    expect(response.status).toBe(403);

    await prisma.user.deleteMany({ where: { email: 'booking-outsider@example.com' } });
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/bookings.test.ts`
Expected: FAIL with 404 on the new routes

- [ ] **Step 3: Implement the two endpoints**

Modify `backend/src/controllers/bookings.controller.ts`. First, add this import to the existing import block at the top of the file (alongside `Response`, `z`, `prisma`, `AuthenticatedRequest`):

```ts
import { BookingStatus } from '@prisma/client';
```

Then add these two functions anywhere after `createBooking`:

```ts
export async function listMyBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusGroup = req.query.status === 'past' ? 'past' : 'upcoming';
  const statuses: BookingStatus[] =
    statusGroup === 'upcoming' ? ['PENDING', 'CONFIRMED'] : ['COMPLETED', 'CANCELLED'];

  const bookings = await prisma.booking.findMany({
    where: { clientId, status: { in: statuses } },
    orderBy: { scheduledAt: statusGroup === 'upcoming' ? 'asc' : 'desc' },
  });

  res.status(200).json({ bookings });
}

export async function getBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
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

  if (booking.clientId !== userId && booking.workerId !== userId) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  res.status(200).json(booking);
}
```

Modify `backend/src/routes/bookings.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { createBooking, listMyBookings, getBooking } from '../controllers/bookings.controller';

export const bookingsRouter = Router();

bookingsRouter.post('/', requireAuth, createBooking);
bookingsRouter.get('/mine', requireAuth, listMyBookings);
bookingsRouter.get('/:id', requireAuth, getBooking);
```

Note the route order: `/mine` must be registered before `/:id`, otherwise Express would match `/mine` as an `:id` parameter value.

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/bookings.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add src/controllers/bookings.controller.ts src/routes/bookings.routes.ts tests/bookings.test.ts
git commit -m "feat: add list-my-bookings and get-booking-detail endpoints"
```

---

### Task 5: Cancel Booking Endpoint

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts`
- Modify: `backend/src/routes/bookings.routes.ts`
- Modify: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `Booking` model, `requireAuth` (Task 3).
- Produces: nothing new for later tasks.

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/bookings.test.ts`:

```ts
describe('POST /api/bookings/:id/cancel', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  it('cancels a pending booking for its own client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/cancel`)
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  });

  it('rejects cancelling someone else\'s booking', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const outsiderSignup = await request(app).post('/api/auth/signup').send({
      email: 'booking-cancel-outsider@example.com',
      password: 'supersecret123',
      fullName: 'Outsider',
    });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/cancel`)
      .set('Authorization', `Bearer ${outsiderSignup.body.token}`);

    expect(response.status).toBe(403);

    await prisma.user.deleteMany({ where: { email: 'booking-cancel-outsider@example.com' } });
  });

  it('rejects cancelling an already-cancelled booking', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/cancel`)
      .set('Authorization', `Bearer ${token}`);

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/cancel`)
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(409);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/bookings.test.ts`
Expected: FAIL with 404 on the new route

- [ ] **Step 3: Implement the endpoint**

Modify `backend/src/controllers/bookings.controller.ts` — add this function:

```ts
export async function cancelBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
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

  if (booking.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who made this booking can cancel it' });
    return;
  }

  if (booking.status !== 'PENDING' && booking.status !== 'CONFIRMED') {
    res.status(409).json({ error: `Cannot cancel a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CANCELLED' } });

  res.status(200).json(updated);
}
```

Modify `backend/src/routes/bookings.routes.ts`:

```ts
import { createBooking, listMyBookings, getBooking, cancelBooking } from '../controllers/bookings.controller';
// ...
bookingsRouter.post('/:id/cancel', requireAuth, cancelBooking);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/bookings.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add src/controllers/bookings.controller.ts src/routes/bookings.routes.ts tests/bookings.test.ts
git commit -m "feat: add cancel-booking endpoint"
```

---

### Task 6: Worker Search Endpoint

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/src/routes/workers.routes.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `WorkerProfile.categoryId` (Task 2), `prisma`.
- Produces: nothing new for later tasks in this plan.

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/workers.test.ts` (a new `describe` block, using the `getPlumbingCategoryId` helper added in Task 2):

```ts
describe('GET /api/workers/search', () => {
  const searchEmail = 'search-worker@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: searchEmail } });
  });

  it('filters workers by categoryId', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: searchEmail,
      password: 'supersecret123',
      fullName: 'Search Worker',
    });
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

    expect(response.status).toBe(200);
    expect(response.body.workers.length).toBeGreaterThan(0);
    expect(response.body.workers.every((w: { categoryId: string }) => w.categoryId === categoryId)).toBe(true);
  });

  it('returns an empty list for a category with no workers', async () => {
    const electrical = await prisma.category.findUniqueOrThrow({ where: { name: 'Tutoring' } });

    const response = await request(app).get(`/api/workers/search?categoryId=${electrical.id}`);

    expect(response.status).toBe(200);
    expect(response.body.workers).toEqual([]);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/workers.test.ts`
Expected: FAIL with 404 (route doesn't exist)

- [ ] **Step 3: Implement the search endpoint**

Modify `backend/src/controllers/workers.controller.ts` — add this function:

```ts
export async function searchWorkers(req: Request, res: Response): Promise<void> {
  const categoryId = typeof req.query.categoryId === 'string' ? req.query.categoryId : undefined;
  const q = typeof req.query.q === 'string' ? req.query.q : undefined;
  const page = Math.max(1, Number(req.query.page) || 1);
  const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 20));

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
    include: { user: { select: { fullName: true, avatarUrl: true } } },
  });

  res.status(200).json({ workers, page, limit });
}
```

This function needs `Request` (not `AuthenticatedRequest`, since it's public). The file's current first line is `import { Response } from 'express';` — change it to:

```ts
import { Request, Response } from 'express';
```

Modify `backend/src/routes/workers.routes.ts`:

```ts
import { createWorkerProfile, getWorkerProfile, searchWorkers } from '../controllers/workers.controller';
// ...
workersRouter.get('/search', searchWorkers);
```

Note the route order: `/search` must be registered before `/profile/:userId` in this router — check the existing file and place `workersRouter.get('/search', searchWorkers)` above the `workersRouter.get('/profile/:userId', ...)` line so `/search` isn't swallowed by a `:userId`-shaped route. (In this case `/search` and `/profile/:userId` don't actually collide since they have different static prefixes — `/search` vs `/profile/...` — so route order doesn't matter here, but keep `/search` grouped with the other public GET routes for readability.)

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/workers.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add src/controllers/workers.controller.ts src/routes/workers.routes.ts tests/workers.test.ts
git commit -m "feat: add worker search endpoint with category filter and text search"
```

---

### Task 7: Favourites

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Create: `backend/src/controllers/favourites.controller.ts`
- Create: `backend/src/routes/favourites.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/favourites.test.ts`

**Interfaces:**
- Consumes: `requireAuth`, `AuthenticatedRequest`, `prisma`.
- Produces: nothing new for later tasks in this plan (this is the last task).

- [ ] **Step 1: Write the failing test**

Create `backend/tests/favourites.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'fav-client@example.com';
const workerEmail = 'fav-worker@example.com';

async function createClientAndToken(): Promise<string> {
  const res = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Fav Client',
  });
  return res.body.token;
}

async function createWorkerUserId(): Promise<string> {
  const signupRes = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Fav Worker',
  });
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${signupRes.body.token}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  return signupRes.body.user.id;
}

describe('Favourites', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('adds, lists, and removes a favourite worker', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const addResponse = await request(app)
      .post('/api/favourites')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId });

    expect(addResponse.status).toBe(201);

    const listResponse = await request(app)
      .get('/api/favourites')
      .set('Authorization', `Bearer ${token}`);

    expect(listResponse.status).toBe(200);
    expect(listResponse.body.favourites).toHaveLength(1);
    expect(listResponse.body.favourites[0].workerId).toBe(workerId);

    const removeResponse = await request(app)
      .delete(`/api/favourites/${workerId}`)
      .set('Authorization', `Bearer ${token}`);

    expect(removeResponse.status).toBe(204);

    const listAfterRemove = await request(app)
      .get('/api/favourites')
      .set('Authorization', `Bearer ${token}`);

    expect(listAfterRemove.body.favourites).toHaveLength(0);
  });

  it('rejects favouriting the same worker twice with a 409', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    await request(app).post('/api/favourites').set('Authorization', `Bearer ${token}`).send({ workerId });

    const response = await request(app)
      .post('/api/favourites')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId });

    expect(response.status).toBe(409);
  });

  it('removing a favourite that does not exist is idempotent (204)', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .delete('/api/favourites/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(204);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/favourites.test.ts`
Expected: FAIL with 404 (routes don't exist)

- [ ] **Step 3: Implement the schema and endpoints**

Modify `backend/prisma/schema.prisma` in two places — same rule as Task 2 and Task 3: both sides of a relation must be added together, in the same migration.

First, add this new model:

```prisma
model Favourite {
  id        String   @id @default(uuid())
  clientId  String
  client    User     @relation(fields: [clientId], references: [id])
  workerId  String
  createdAt DateTime @default(now())

  @@unique([clientId, workerId])
  @@map("favourites")
}
```

Second, add the back-relation to the existing `User` model — find the `bookingsAsClient`/`bookingsAsWorker` lines added in Task 3 and add this line alongside them:

```prisma
  favourites Favourite[]
```

Run:
```
npx prisma migrate dev --name add_favourites
```

Create `backend/src/controllers/favourites.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const addFavouriteSchema = z.object({ workerId: z.string().uuid() });

export async function addFavourite(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = addFavouriteSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  try {
    const favourite = await prisma.favourite.create({
      data: { clientId, workerId: parseResult.data.workerId },
    });
    res.status(201).json(favourite);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'This worker is already in your favourites' });
      return;
    }
    throw error;
  }
}

export async function listFavourites(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const favourites = await prisma.favourite.findMany({ where: { clientId }, orderBy: { createdAt: 'desc' } });

  res.status(200).json({ favourites });
}

export async function removeFavourite(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { workerId } = req.params;

  await prisma.favourite.deleteMany({ where: { clientId, workerId } });

  res.status(204).send();
}
```

Note: `removeFavourite` uses `deleteMany` (not `delete`) specifically because `delete` throws if no row matches, and this endpoint is intentionally idempotent — removing a non-existent favourite is still a 204, not a 404.

Create `backend/src/routes/favourites.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { addFavourite, listFavourites, removeFavourite } from '../controllers/favourites.controller';

export const favouritesRouter = Router();

favouritesRouter.post('/', requireAuth, addFavourite);
favouritesRouter.get('/', requireAuth, listFavourites);
favouritesRouter.delete('/:workerId', requireAuth, removeFavourite);
```

Modify `backend/src/app.ts` — add the import and mount line:

```ts
import { favouritesRouter } from './routes/favourites.routes';
// ...
app.use('/api/favourites', favouritesRouter);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/favourites.test.ts`
Expected: PASS

- [ ] **Step 5: Run the full test suite**

Run: `npx jest`
Expected: All tests across the foundation plan (Tasks 1-9) and this plan (Tasks 1-7) pass together.

- [ ] **Step 6: Commit**

```bash
git add prisma/schema.prisma prisma/migrations src/controllers/favourites.controller.ts src/routes/favourites.routes.ts src/app.ts tests/favourites.test.ts
git commit -m "feat: add favourites (add/list/remove worker)"
```

---

## What's Next (separate plans, not part of this one)

- **Worker Operations + Reviews:** worker-side booking response (accept/decline), mark-job-complete, then reviews (only possible once a booking can reach COMPLETED)
- **Worker Subscription:** Stripe billing for the $5/month plan
- **Admin Backend:** admin auth/2FA, worker verification workflow, disputes, revenue
- **Chat:** Socket.io real-time messaging, custom quotes
