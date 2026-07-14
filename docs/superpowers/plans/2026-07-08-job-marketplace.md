# Job Marketplace (Reverse Marketplace) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the "Post a Job" reverse-marketplace flow (design screens Z1–Z4): a client posts a job with no specific worker chosen, verified workers browse and send offers, the client accepts one, the accepted worker proposes an appointment, and confirming it creates the real `Booking`.

**Architecture:** Three new Prisma models (`JobPost`, `JobOffer`, `AppointmentRequest`) with their own lifecycle status enums, plus two new nullable reference columns on the existing `Message` model so an offer or an appointment proposal can render inline in chat (extending the content/imageUrl exclusivity rule already established). Three new route files (`jobPosts.routes.ts` at `/api/job-posts`, `offers.routes.ts` at `/api/offers`, `appointments.routes.ts` at `/api/appointments`) following the existing `routes → controllers → lib/prisma.ts` layering.

**Tech Stack:** TypeScript (`strict: true`), Express, Prisma + PostgreSQL (Neon), Zod, JWT auth (`requireAuth` + `asyncHandler`), Jest + Supertest (tests hit the real Neon database).

**Design spec:** `docs/superpowers/specs/2026-07-08-job-marketplace-design.md` — read this first for the full rationale; this plan implements it task-by-task.

## Global Constraints

- Every new endpoint requires `requireAuth` and is wrapped in `asyncHandler` (the async error-handling middleware already in `app.ts`) — `AuthenticatedRequest`, `req.user?.userId` checked first with a `401` guard, Zod `safeParse` with `res.status(400).json({ error: parseResult.error.flatten().fieldErrors })` on failure, not-found → `404`, wrong-user → `403`, wrong-state → `409` — exactly the existing controller conventions used everywhere else in this backend.
- Admin accounts (`role: 'ADMIN'`) can never post a job — checked explicitly in `createJobPost`, mirroring `startConversation`'s existing admin check. Every other endpoint in this plan naturally rejects an admin caller through its own ownership/worker-gating checks (an admin has no `WorkerProfile` and is never a `JobPost.clientId`) — don't add redundant explicit admin checks elsewhere.
- Job Board browsing (`GET /api/job-posts`) and offer submission (`POST /api/job-posts/:id/offers`) require the exact same base gate already enforced on worker search/profile visibility in `workers.controller.ts` (`subscriptionStatus` in `TRIALING`/`ACTIVE`, `user.suspended === false`) — reuse the exported `VISIBLE_SUBSCRIPTION_STATUSES` constant, don't redefine it — **plus** an additional `verificationStatus === 'APPROVED'` check that the general search/profile endpoints do **not** enforce. This is an intentional, feature-specific divergence (the design's own copy: "Only verified pros can send offers"), not an inconsistency to "fix" against the general precedent.
- One offer per `(jobPostId, workerId)`, enforced by the `@@unique([jobPostId, workerId])` constraint on `JobOffer` — a duplicate attempt returns `409`, caught via the same `Prisma.PrismaClientKnownRequestError` / `P2002` pattern already used in `createWorkerProfile`.
- A `Message` row has exactly one of `content`, `imageUrl`, `jobOfferId`, `appointmentRequestId` set — each creating endpoint only ever sets the one field it owns (the same rule the image-message plan established for `content`/`imageUrl`, now extended to four variants).
- `AppointmentRequest.proposedStartTime`/`proposedEndTime` are accepted and stored as full ISO datetimes (`z.string().datetime()`), matching `createBookingSchema`'s existing `scheduledAt` convention — never separate date+time-string fields.
- Multi-write state transitions that must succeed or fail together (`acceptOffer`'s three updates; `confirmAppointment`'s appointment-confirm + booking-create) use `prisma.$transaction([...])` — a pattern not used elsewhere in this codebase yet, but necessary here: without it, a crash between writes could leave e.g. an offer marked `ACCEPTED` while its job post is still `ACTIVE`.
- After this plan's migration lands on `main`, `npx prisma generate` must be run in `backend/` before `npm test` will pass — the same recurring step called out in every schema-changing plan in this project.
- Tests hit the real Neon test database (no mocks — nothing in this feature calls an external service). Follow the existing pattern exactly: signup via `POST /api/auth/signup`, unique fixed test emails per file, `afterEach` cleanup scoped to those emails, `afterAll` calls `prisma.$disconnect()`. A fully-eligible worker fixture is created via `POST /api/workers/profile` followed by `prisma.workerProfile.update({ data: { verificationStatus: 'APPROVED', subscriptionStatus: 'ACTIVE' } })`, matching the existing precedent in `workers.test.ts` of setting `subscriptionStatus` directly rather than driving the real Stripe/admin-approval flow.

### Deliberately excluded from this plan

- No changes to `POST /api/bookings` or its existing lifecycle.
- No cap on offers per job post, no auto-expiry for stale job posts.
- No explicit "decline an appointment" endpoint — only `confirm`. A client who doesn't like a proposed time says so via an ordinary chat message; the worker proposes again.
- No geocoding, lat/lng, or distance-based sorting.
- No freeform "Custom Quote" messages outside this flow — a quote card only ever originates from a `JobOffer` against a `JobPost`.
- No push notifications for new job posts, offers, or appointment proposals.

## File Structure

- Modify: `backend/prisma/schema.prisma` — new enums (`JobUrgency`, `JobBudgetMode`, `JobPostStatus`, `JobOfferStatus`, `AppointmentRequestStatus`), new models (`JobPost`, `JobOffer`, `AppointmentRequest`), two new relation fields on `User`, two new nullable columns + relations on `Message`.
- Modify: `backend/src/controllers/workers.controller.ts` — export the existing `VISIBLE_SUBSCRIPTION_STATUSES` constant for reuse.
- Create: `backend/src/controllers/jobPosts.controller.ts` — `createJobPost`, `listJobBoard`, `getJobPost`, `cancelJobPost`.
- Create: `backend/src/controllers/jobOffers.controller.ts` — `sendOffer`, `acceptOffer`, `declineOffer`.
- Create: `backend/src/controllers/appointments.controller.ts` — `proposeAppointment`, `confirmAppointment`.
- Create: `backend/src/routes/jobPosts.routes.ts` — mounted at `/api/job-posts`.
- Create: `backend/src/routes/offers.routes.ts` — mounted at `/api/offers`.
- Create: `backend/src/routes/appointments.routes.ts` — mounted at `/api/appointments`.
- Modify: `backend/src/controllers/chat.controller.ts` — `listConversations`'s `lastMessage` shape and `listMessages`'s query gain `jobOffer`/`appointmentRequest` nested data.
- Modify: `backend/src/app.ts` — import and mount the three new routers.
- Create: `backend/tests/jobPosts.test.ts` — all tests for this plan.

---

### Task 1: Schema + JobPost create/browse/detail/cancel

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Modify: `backend/src/controllers/workers.controller.ts:28` (`export` the constant)
- Create: `backend/src/controllers/jobPosts.controller.ts`
- Create: `backend/src/routes/jobPosts.routes.ts`
- Modify: `backend/src/app.ts`
- Create: `backend/tests/jobPosts.test.ts`

**Interfaces:**
- Consumes: `AuthenticatedRequest` from `../middleware/auth`, `prisma` from `../lib/prisma`, `asyncHandler` from `../middleware/asyncHandler`, `VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[]` (now exported from `./workers.controller`).
- Produces: `JobPost`/`JobOffer`/`AppointmentRequest` Prisma models. `createJobPost`, `listJobBoard`, `getJobPost`, `cancelJobPost` (all `(req: AuthenticatedRequest, res: Response): Promise<void>`). `jobPostsRouter: Router` mounted at `/api/job-posts`.

- [ ] **Step 1: Update the schema**

Open `backend/prisma/schema.prisma`. Add these five enums immediately after the existing `InvoiceStatus` enum (before `model User`):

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
```

Add these two relation fields to the `User` model, immediately after `messagesSent Message[]`:

```prisma
  jobPosts  JobPost[]
  jobOffers JobOffer[]
```

Add `jobOfferId`/`appointmentRequestId` to the `Message` model — find `imageUrl String?` and add immediately after it:

```prisma
  jobOfferId           String?
  jobOffer             JobOffer?           @relation(fields: [jobOfferId], references: [id])
  appointmentRequestId String?
  appointmentRequest   AppointmentRequest? @relation(fields: [appointmentRequestId], references: [id])
```

Add these three new models at the end of the file, after the `Message` model:

```prisma
model JobPost {
  id          String        @id @default(uuid())
  clientId    String
  client      User          @relation(fields: [clientId], references: [id], onDelete: Cascade)
  categoryId  String
  category    Category      @relation(fields: [categoryId], references: [id])
  title       String
  description String
  photoUrls   String[]
  address     String
  areaLabel   String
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
  id               String         @id @default(uuid())
  jobPostId        String
  jobPost          JobPost        @relation(fields: [jobPostId], references: [id], onDelete: Cascade)
  workerId         String
  worker           User           @relation(fields: [workerId], references: [id], onDelete: Cascade)
  price            Decimal        @db.Decimal(10, 2)
  estimatedMinutes Int
  message          String
  status           JobOfferStatus @default(PENDING)
  createdAt        DateTime       @default(now())
  updatedAt        DateTime       @updatedAt

  appointmentRequests AppointmentRequest[]
  messages            Message[]

  @@unique([jobPostId, workerId])
  @@map("job_offers")
}

model AppointmentRequest {
  id                String                    @id @default(uuid())
  jobOfferId        String
  jobOffer          JobOffer                  @relation(fields: [jobOfferId], references: [id], onDelete: Cascade)
  proposedStartTime DateTime
  proposedEndTime   DateTime
  proposedAddress   String
  status            AppointmentRequestStatus  @default(PENDING)
  createdAt         DateTime                  @default(now())

  messages Message[]

  @@map("appointment_requests")
}
```

Also add a back-relation on `Category` — find `workerProfiles WorkerProfile[]` in the `Category` model and add immediately after it:

```prisma
  jobPosts JobPost[]
```

- [ ] **Step 2: Run the migration**

Run (from `backend/`): `npx prisma migrate dev --name add_job_marketplace`

Expected: migration applies cleanly (all additive — new tables, new nullable columns), Prisma client regenerates. If you see an `EPERM`/rename warning on the query-engine binary, that is a known-harmless Windows quirk — confirm the client actually updated by checking that `node_modules/.prisma/client/index.d.ts` contains `JobPost`.

- [ ] **Step 3: Export the shared visibility constant**

Open `backend/src/controllers/workers.controller.ts`. Change:

```ts
const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];
```

to:

```ts
export const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];
```

- [ ] **Step 4: Write the failing tests**

Create `backend/tests/jobPosts.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'jobpost-client@example.com';
const workerEmail = 'jobpost-worker@example.com';
const otherClientEmail = 'jobpost-other-client@example.com';
const adminEmail = 'jobpost-admin@example.com';
const ALL_TEST_EMAILS = [clientEmail, workerEmail, otherClientEmail, adminEmail];

async function getCategoryId(name: string): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name } });
  return category.id;
}

async function createUserAndToken(email: string, fullName: string): Promise<{ token: string; userId: string }> {
  const res = await request(app).post('/api/auth/signup').send({ email, password: 'supersecret123', fullName });
  return { token: res.body.token, userId: res.body.user.id };
}

async function createAdminAndToken(): Promise<{ token: string; userId: string }> {
  const signup = await request(app)
    .post('/api/auth/signup')
    .send({ email: adminEmail, password: 'supersecret123', fullName: 'Job Admin' });
  await prisma.user.update({ where: { email: adminEmail }, data: { role: 'ADMIN' } });
  const login = await request(app).post('/api/auth/login').send({ email: adminEmail, password: 'supersecret123' });
  return { token: login.body.token, userId: signup.body.user.id };
}

async function createEligibleWorkerAndToken(
  email: string,
  fullName: string,
  categoryId: string
): Promise<{ token: string; userId: string }> {
  const { token, userId } = await createUserAndToken(email, fullName);
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
  await prisma.workerProfile.update({
    where: { userId },
    data: { verificationStatus: 'APPROVED', subscriptionStatus: 'ACTIVE' },
  });
  return { token, userId };
}

function validJobPostPayload(categoryId: string): Record<string, unknown> {
  return {
    categoryId,
    title: 'Kitchen sink is leaking',
    description: 'Leaky pipe under the kitchen sink, dripping constantly.',
    address: '142 Market St, San Francisco',
    areaLabel: 'Market St area',
    urgency: 'ASAP',
    budgetMode: 'OPEN_TO_QUOTES',
  };
}

async function cleanupJobPostFixtures(): Promise<void> {
  await prisma.appointmentRequest.deleteMany({ where: { jobOffer: { worker: { email: { in: ALL_TEST_EMAILS } } } } });
  await prisma.jobOffer.deleteMany({ where: { worker: { email: { in: ALL_TEST_EMAILS } } } });
  await prisma.jobPost.deleteMany({ where: { client: { email: { in: ALL_TEST_EMAILS } } } });
  await prisma.message.deleteMany({ where: { sender: { email: { in: ALL_TEST_EMAILS } } } });
  await prisma.conversation.deleteMany({
    where: {
      OR: [
        { participantOne: { email: { in: ALL_TEST_EMAILS } } },
        { participantTwo: { email: { in: ALL_TEST_EMAILS } } },
      ],
    },
  });
  await prisma.user.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
}

describe('POST /api/job-posts', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a job post for the authenticated client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    expect(response.status).toBe(201);
    expect(response.body.title).toBe('Kitchen sink is leaking');
    expect(response.body.status).toBe('ACTIVE');
    expect(response.body.clientId).toBe(client.userId);
  });

  it('rejects a nonexistent categoryId', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload('00000000-0000-0000-0000-000000000000'));

    expect(response.status).toBe(400);
  });

  it('rejects SET_RANGE budget mode without budgetMin/budgetMax', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), budgetMode: 'SET_RANGE' });

    expect(response.status).toBe(400);
  });

  it('accepts a SET_RANGE budget with valid min/max', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), budgetMode: 'SET_RANGE', budgetMin: 250, budgetMax: 350 });

    expect(response.status).toBe(201);
    expect(Number(response.body.budgetMin)).toBe(250);
    expect(Number(response.body.budgetMax)).toBe(350);
  });

  it('rejects an admin account posting a job', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const admin = await createAdminAndToken();

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${admin.token}`)
      .send(validJobPostPayload(categoryId));

    expect(response.status).toBe(400);
  });
});

describe('POST /api/job-posts/:id/cancel', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('cancels an active job post owned by the caller', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  });

  it('rejects cancellation by a non-owner', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects cancelling an already-cancelled job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(409);
  });
});

describe('GET /api/job-posts/:id', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns the full job post, including address, to its owning client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.address).toBe('142 Market St, San Francisco');
    expect(response.body.offers).toEqual([]);
  });

  it('returns public fields without the address to a gated worker, with hasOffered false', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.address).toBeUndefined();
    expect(response.body.offers).toBeUndefined();
    expect(response.body.hasOffered).toBe(false);
  });

  it('rejects a non-gated worker (no worker profile at all)', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('returns 404 for a nonexistent job post', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .get('/api/job-posts/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(404);
  });
});

describe('GET /api/job-posts (Job Board)', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it("lists active job posts in the worker's own category", async () => {
    const plumbingId = await getCategoryId('Plumbing');
    const electricalId = await getCategoryId('Electrical');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', plumbingId);
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(plumbingId));
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(electricalId), categoryId: electricalId });

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.jobPosts).toHaveLength(1);
    expect(response.body.jobPosts[0].categoryId).toBe(plumbingId);
    expect(response.body.jobPosts[0].address).toBeUndefined();
    expect(response.body.jobPosts[0].hasOffered).toBe(false);
  });

  it('excludes non-ACTIVE job posts', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.jobPosts).toHaveLength(0);
  });

  it('rejects a worker who is not yet verified', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const { token } = await createUserAndToken(workerEmail, 'Marcus Worker');
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
    const user = await prisma.user.findUniqueOrThrow({ where: { email: workerEmail } });
    await prisma.workerProfile.update({ where: { userId: user.id }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(403);
  });

  it('rejects a caller with no worker profile at all', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(403);
  });
});
```

- [ ] **Step 5: Run the tests to verify they fail**

Run: `npx jest tests/jobPosts.test.ts`
Expected: FAIL — none of `POST /api/job-posts`, `GET /api/job-posts`, `GET /api/job-posts/:id`, `POST /api/job-posts/:id/cancel` are registered yet (`404`s across the board).

- [ ] **Step 6: Implement the controller**

Create `backend/src/controllers/jobPosts.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

const createJobPostSchema = z
  .object({
    categoryId: z.string().uuid(),
    title: z.string().min(3),
    description: z.string().min(3),
    photoUrls: z.array(z.string().url()).optional(),
    address: z.string().min(3),
    areaLabel: z.string().min(2),
    urgency: z.enum(['ASAP', 'THIS_WEEK', 'FLEXIBLE']),
    budgetMode: z.enum(['OPEN_TO_QUOTES', 'SET_RANGE']),
    budgetMin: z.number().positive().optional(),
    budgetMax: z.number().positive().optional(),
  })
  .refine(
    (data) =>
      data.budgetMode !== 'SET_RANGE' ||
      (data.budgetMin !== undefined && data.budgetMax !== undefined && data.budgetMin <= data.budgetMax),
    {
      message: 'budgetMin and budgetMax are required and budgetMin must be <= budgetMax when budgetMode is SET_RANGE',
      path: ['budgetMin'],
    }
  );

export async function createJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  if (req.user?.role === 'ADMIN') {
    res.status(400).json({ error: 'Admin accounts cannot post jobs' });
    return;
  }

  const parseResult = createJobPostSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { categoryId, budgetMode, budgetMin, budgetMax, photoUrls, ...rest } = parseResult.data;

  const category = await prisma.category.findUnique({ where: { id: categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an existing category' });
    return;
  }

  const jobPost = await prisma.jobPost.create({
    data: {
      clientId,
      categoryId,
      budgetMode,
      budgetMin: budgetMode === 'SET_RANGE' ? budgetMin : null,
      budgetMax: budgetMode === 'SET_RANGE' ? budgetMax : null,
      photoUrls: photoUrls ?? [],
      ...rest,
    },
  });

  res.status(201).json(jobPost);
}

export async function listJobBoard(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const workerProfile = await prisma.workerProfile.findUnique({
    where: { userId: workerId },
    include: { user: { select: { suspended: true } } },
  });

  if (
    !workerProfile ||
    workerProfile.verificationStatus !== 'APPROVED' ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(workerProfile.subscriptionStatus) ||
    workerProfile.user.suspended
  ) {
    res.status(403).json({ error: 'Only verified, active workers can browse the Job Board' });
    return;
  }

  const jobPosts = await prisma.jobPost.findMany({
    where: { status: 'ACTIVE', categoryId: workerProfile.categoryId },
    orderBy: { createdAt: 'desc' },
    include: { offers: { where: { workerId }, select: { id: true } } },
  });

  const result = jobPosts.map((jp) => {
    const { address, offers, ...publicFields } = jp;
    return { ...publicFields, hasOffered: offers.length > 0 };
  });

  res.status(200).json({ jobPosts: result });
}

export async function getJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const jobPost = await prisma.jobPost.findUnique({
    where: { id },
    include: {
      offers: {
        orderBy: { createdAt: 'asc' },
        include: { worker: { select: { fullName: true, avatarUrl: true } } },
      },
    },
  });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.clientId === userId) {
    res.status(200).json(jobPost);
    return;
  }

  const workerProfile = await prisma.workerProfile.findUnique({
    where: { userId },
    include: { user: { select: { suspended: true } } },
  });

  const isGatedWorker =
    !!workerProfile &&
    workerProfile.verificationStatus === 'APPROVED' &&
    VISIBLE_SUBSCRIPTION_STATUSES.includes(workerProfile.subscriptionStatus) &&
    !workerProfile.user.suspended;

  if (!isGatedWorker) {
    res.status(403).json({ error: 'You do not have access to this job post' });
    return;
  }

  // Workers never see the address (revealed only after their offer is
  // accepted) or the list of competing offers -- only whether they
  // personally have already offered.
  const { address, offers, ...publicJobPost } = jobPost;
  res.status(200).json({ ...publicJobPost, hasOffered: offers.some((o) => o.workerId === userId) });
}

export async function cancelJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const jobPost = await prisma.jobPost.findUnique({ where: { id } });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can cancel it' });
    return;
  }

  if (jobPost.status !== 'ACTIVE') {
    res.status(409).json({ error: `Cannot cancel a job post with status ${jobPost.status}` });
    return;
  }

  const updated = await prisma.jobPost.update({ where: { id }, data: { status: 'CANCELLED' } });

  res.status(200).json(updated);
}
```

- [ ] **Step 7: Implement the routes and mount them**

Create `backend/src/routes/jobPosts.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { createJobPost, listJobBoard, getJobPost, cancelJobPost } from '../controllers/jobPosts.controller';

export const jobPostsRouter = Router();

jobPostsRouter.post('/', requireAuth, asyncHandler(createJobPost));
jobPostsRouter.get('/', requireAuth, asyncHandler(listJobBoard));
jobPostsRouter.get('/:id', requireAuth, asyncHandler(getJobPost));
jobPostsRouter.post('/:id/cancel', requireAuth, asyncHandler(cancelJobPost));
```

Modify `backend/src/app.ts`: add the import alongside the other route imports —

```ts
import { jobPostsRouter } from './routes/jobPosts.routes';
```

— and mount it alongside the other `app.use('/api/...')` lines, before the terminal error handler:

```ts
  app.use('/api/job-posts', jobPostsRouter);
```

- [ ] **Step 8: Run the tests to verify they pass**

Run: `npx jest tests/jobPosts.test.ts`
Expected: PASS (16 tests)

- [ ] **Step 9: Run the full suite**

Run: `npm test`
Expected: PASS (204 tests — 188 existing + 16 new)

- [ ] **Step 10: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/workers.controller.ts backend/src/controllers/jobPosts.controller.ts backend/src/routes/jobPosts.routes.ts backend/src/app.ts backend/tests/jobPosts.test.ts
git commit -m "feat: add job post create/browse/detail/cancel endpoints"
```

---

### Task 2: JobOffer send/accept/decline

**Files:**
- Create: `backend/src/controllers/jobOffers.controller.ts`
- Modify: `backend/src/routes/jobPosts.routes.ts` (add the nested send-offer route)
- Create: `backend/src/routes/offers.routes.ts`
- Modify: `backend/src/app.ts`
- Modify: `backend/src/controllers/chat.controller.ts` (`listConversations`, `listMessages` gain `jobOffer` data)
- Test: `backend/tests/jobPosts.test.ts`

**Interfaces:**
- Consumes: `JobPost`/`JobOffer` from Task 1, `VISIBLE_SUBSCRIPTION_STATUSES` from `./workers.controller`, `Prisma` namespace from `@prisma/client` (for `P2002` duplicate detection).
- Produces: `sendOffer`, `acceptOffer`, `declineOffer` (all `(req: AuthenticatedRequest, res: Response): Promise<void>`), mounted as `POST /api/job-posts/:id/offers`, `POST /api/offers/:id/accept`, `POST /api/offers/:id/decline`.

- [ ] **Step 1: Write the failing tests**

Append to `backend/tests/jobPosts.test.ts`:

```ts
describe('POST /api/job-posts/:id/offers', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('sends an offer, creates a conversation, and posts a quote-card message', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'I can come today at 4 PM.' });

    expect(response.status).toBe(201);
    expect(Number(response.body.price)).toBe(95);
    expect(response.body.status).toBe('PENDING');

    const messagesRes = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${client.token}`);
    expect(messagesRes.body.conversations).toHaveLength(1);
    expect(messagesRes.body.conversations[0].lastMessage.jobOffer.id).toBe(response.body.id);
  });

  it('rejects a duplicate offer from the same worker on the same job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'First offer' });

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 90, estimatedMinutes: 40, message: 'Second offer' });

    expect(response.status).toBe(409);
  });

  it('rejects an offer on a non-ACTIVE job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Too late?' });

    expect(response.status).toBe(409);
  });

  it('rejects an offer from a worker who is not verified', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const { token: workerToken } = await createUserAndToken(workerEmail, 'Marcus Worker');
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Not verified yet' });

    expect(response.status).toBe(403);
  });
});

describe('POST /api/offers/:id/accept', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('accepts an offer, declines the others, and fills the job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const workerA = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const workerB = await createEligibleWorkerAndToken(otherClientEmail, 'Daniel Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerARes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${workerA.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer A' });
    const offerBRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${workerB.token}`)
      .send({ price: 85, estimatedMinutes: 60, message: 'Offer B' });

    const response = await request(app)
      .post(`/api/offers/${offerARes.body.id}/accept`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('ACCEPTED');

    const declinedOffer = await prisma.jobOffer.findUniqueOrThrow({ where: { id: offerBRes.body.id } });
    expect(declinedOffer.status).toBe('DECLINED');

    const jobPost = await prisma.jobPost.findUniqueOrThrow({ where: { id: jobPostRes.body.id } });
    expect(jobPost.status).toBe('FILLED');
  });

  it('rejects accept by a non-owner client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/accept`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects accepting an already-accepted offer', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });
    await request(app).post(`/api/offers/${offerRes.body.id}/accept`).set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/accept`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(409);
  });
});

describe('POST /api/offers/:id/decline', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('declines a single offer without closing the job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/decline`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('DECLINED');

    const jobPost = await prisma.jobPost.findUniqueOrThrow({ where: { id: jobPostRes.body.id } });
    expect(jobPost.status).toBe('ACTIVE');
  });

  it('rejects decline by a non-owner client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/decline`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `npx jest tests/jobPosts.test.ts`
Expected: FAIL — `POST /api/job-posts/:id/offers`, `POST /api/offers/:id/accept`, `POST /api/offers/:id/decline` are not registered yet, and the `lastMessage.jobOffer` assertion fails since that data isn't rendered yet.

- [ ] **Step 3: Implement the controller**

Create `backend/src/controllers/jobOffers.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

const sendOfferSchema = z.object({
  price: z.number().positive().max(99999999.99),
  estimatedMinutes: z.number().int().positive(),
  message: z.string().min(1).max(1000),
});

export async function sendOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = sendOfferSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const workerProfile = await prisma.workerProfile.findUnique({
    where: { userId: workerId },
    include: { user: { select: { suspended: true } } },
  });

  if (
    !workerProfile ||
    workerProfile.verificationStatus !== 'APPROVED' ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(workerProfile.subscriptionStatus) ||
    workerProfile.user.suspended
  ) {
    res.status(403).json({ error: 'Only verified, active workers can send offers' });
    return;
  }

  const { id: jobPostId } = req.params;
  const jobPost = await prisma.jobPost.findUnique({ where: { id: jobPostId } });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.status !== 'ACTIVE') {
    res.status(409).json({ error: `Cannot send an offer on a job post with status ${jobPost.status}` });
    return;
  }

  const [participantOneId, participantTwoId] = [jobPost.clientId, workerId].sort();
  const conversation = await prisma.conversation.upsert({
    where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
    create: { participantOneId, participantTwoId },
    update: {},
  });

  let offer;
  try {
    offer = await prisma.jobOffer.create({
      data: { jobPostId, workerId, ...parseResult.data },
    });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'You have already sent an offer on this job post' });
      return;
    }
    throw error;
  }

  await prisma.message.create({
    data: { conversationId: conversation.id, senderId: workerId, jobOfferId: offer.id },
  });

  res.status(201).json(offer);
}

export async function acceptOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can accept an offer' });
    return;
  }

  if (offer.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot accept an offer with status ${offer.status}` });
    return;
  }

  const [updatedOffer] = await prisma.$transaction([
    prisma.jobOffer.update({ where: { id }, data: { status: 'ACCEPTED' } }),
    prisma.jobOffer.updateMany({
      where: { jobPostId: offer.jobPostId, id: { not: id }, status: 'PENDING' },
      data: { status: 'DECLINED' },
    }),
    prisma.jobPost.update({ where: { id: offer.jobPostId }, data: { status: 'FILLED' } }),
  ]);

  res.status(200).json(updatedOffer);
}

export async function declineOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can decline an offer' });
    return;
  }

  if (offer.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot decline an offer with status ${offer.status}` });
    return;
  }

  const updated = await prisma.jobOffer.update({ where: { id }, data: { status: 'DECLINED' } });

  res.status(200).json(updated);
}
```

- [ ] **Step 4: Wire up the routes**

Modify `backend/src/routes/jobPosts.routes.ts` to its final form:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { createJobPost, listJobBoard, getJobPost, cancelJobPost } from '../controllers/jobPosts.controller';
import { sendOffer } from '../controllers/jobOffers.controller';

export const jobPostsRouter = Router();

jobPostsRouter.post('/', requireAuth, asyncHandler(createJobPost));
jobPostsRouter.get('/', requireAuth, asyncHandler(listJobBoard));
jobPostsRouter.get('/:id', requireAuth, asyncHandler(getJobPost));
jobPostsRouter.post('/:id/cancel', requireAuth, asyncHandler(cancelJobPost));
jobPostsRouter.post('/:id/offers', requireAuth, asyncHandler(sendOffer));
```

Create `backend/src/routes/offers.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { acceptOffer, declineOffer } from '../controllers/jobOffers.controller';

export const offersRouter = Router();

offersRouter.post('/:id/accept', requireAuth, asyncHandler(acceptOffer));
offersRouter.post('/:id/decline', requireAuth, asyncHandler(declineOffer));
```

Modify `backend/src/app.ts`: add the import —

```ts
import { offersRouter } from './routes/offers.routes';
```

— and mount it:

```ts
  app.use('/api/offers', offersRouter);
```

- [ ] **Step 5: Render the quote card in chat**

Modify `backend/src/controllers/chat.controller.ts`. In `listConversations`, find the `messages` include:

```ts
      messages: { orderBy: { createdAt: 'desc' }, take: 1 },
```

Replace with:

```ts
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true } },
```

Then find the `lastMessage` shape:

```ts
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

Replace with:

```ts
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

In `listMessages`, find:

```ts
  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
  });
```

Replace with:

```ts
  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: { jobOffer: true },
  });
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `npx jest tests/jobPosts.test.ts`
Expected: PASS (24 tests — 16 from Task 1 plus 8 new)

- [ ] **Step 7: Run the full suite**

Run: `npm test`
Expected: PASS (212 tests — 204 existing + 8 new)

- [ ] **Step 8: Commit**

```bash
git add backend/src/controllers/jobOffers.controller.ts backend/src/routes/jobPosts.routes.ts backend/src/routes/offers.routes.ts backend/src/app.ts backend/src/controllers/chat.controller.ts backend/tests/jobPosts.test.ts
git commit -m "feat: add job offer send/accept/decline endpoints"
```

---

### Task 3: AppointmentRequest propose/confirm → Booking bridge

**Files:**
- Create: `backend/src/controllers/appointments.controller.ts`
- Modify: `backend/src/routes/offers.routes.ts` (add the nested propose-appointment route)
- Create: `backend/src/routes/appointments.routes.ts`
- Modify: `backend/src/app.ts`
- Modify: `backend/src/controllers/chat.controller.ts` (`listConversations`, `listMessages` gain `appointmentRequest` data)
- Test: `backend/tests/jobPosts.test.ts`

**Interfaces:**
- Consumes: `JobOffer`/`AppointmentRequest`/`Booking` Prisma models, `AuthenticatedRequest`, `asyncHandler`.
- Produces: `proposeAppointment`, `confirmAppointment` (both `(req: AuthenticatedRequest, res: Response): Promise<void>`), mounted as `POST /api/offers/:id/appointment`, `POST /api/appointments/:id/confirm`.

- [ ] **Step 1: Write the failing tests**

Append to `backend/tests/jobPosts.test.ts`:

```ts
async function acceptedOfferFixture(): Promise<{
  clientToken: string;
  workerToken: string;
  offerId: string;
}> {
  const categoryId = await getCategoryId('Plumbing');
  const client = await createUserAndToken(clientEmail, 'Jenna Client');
  const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
  const jobPostRes = await request(app)
    .post('/api/job-posts')
    .set('Authorization', `Bearer ${client.token}`)
    .send(validJobPostPayload(categoryId));
  const offerRes = await request(app)
    .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
    .set('Authorization', `Bearer ${worker.token}`)
    .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });
  await request(app).post(`/api/offers/${offerRes.body.id}/accept`).set('Authorization', `Bearer ${client.token}`);

  return { clientToken: client.token, workerToken: worker.token, offerId: offerRes.body.id };
}

describe('POST /api/offers/:id/appointment', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('proposes an appointment and posts an appointment-card message', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();

    const response = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(201);
    expect(response.body.status).toBe('PENDING');

    const conversationsRes = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${clientToken}`);
    expect(conversationsRes.body.conversations[0].lastMessage.appointmentRequest.id).toBe(response.body.id);
  });

  it('rejects an appointment proposal for an offer that is not yet accepted', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/appointment`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(409);
  });

  it('rejects a proposal from a worker who does not own the offer', async () => {
    const { offerId } = await acceptedOfferFixture();
    const categoryId = await getCategoryId('Plumbing');
    const otherWorker = await createEligibleWorkerAndToken(otherClientEmail, 'Daniel Worker', categoryId);

    const response = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${otherWorker.token}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(403);
  });
});

describe('POST /api/appointments/:id/confirm', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('confirms an appointment and creates the Booking', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();
    const appointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${appointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.appointmentRequest.status).toBe('CONFIRMED');
    expect(response.body.booking.scheduledAt).toBe('2026-05-26T09:00:00.000Z');
    expect(response.body.booking.address).toBe('142 Market St, San Francisco');
    expect(response.body.booking.finalAmount).toBeNull();
  });

  it('rejects confirm by a non-owner client', async () => {
    const { workerToken, offerId } = await acceptedOfferFixture();
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const appointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${appointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects confirming twice for the same offer', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();
    const firstAppointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });
    await request(app)
      .post(`/api/appointments/${firstAppointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);
    const secondAppointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-27T09:00:00.000Z',
        proposedEndTime: '2026-05-27T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${secondAppointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(409);
  });
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `npx jest tests/jobPosts.test.ts`
Expected: FAIL — `POST /api/offers/:id/appointment` and `POST /api/appointments/:id/confirm` are not registered yet, and the `lastMessage.appointmentRequest` assertion fails since that data isn't rendered yet.

- [ ] **Step 3: Implement the controller**

Create `backend/src/controllers/appointments.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const proposeAppointmentSchema = z.object({
  proposedStartTime: z.string().datetime(),
  proposedEndTime: z.string().datetime(),
  proposedAddress: z.string().min(3),
});

export async function proposeAppointment(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = proposeAppointmentSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: offerId } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id: offerId }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.workerId !== workerId) {
    res.status(403).json({ error: 'Only the worker who sent this offer can propose an appointment' });
    return;
  }

  if (offer.status !== 'ACCEPTED') {
    res.status(409).json({ error: 'Can only propose an appointment for an accepted offer' });
    return;
  }

  const { proposedStartTime, proposedEndTime, proposedAddress } = parseResult.data;

  const appointmentRequest = await prisma.appointmentRequest.create({
    data: {
      jobOfferId: offerId,
      proposedStartTime: new Date(proposedStartTime),
      proposedEndTime: new Date(proposedEndTime),
      proposedAddress,
    },
  });

  const [participantOneId, participantTwoId] = [offer.jobPost.clientId, workerId].sort();
  const conversation = await prisma.conversation.upsert({
    where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
    create: { participantOneId, participantTwoId },
    update: {},
  });

  await prisma.message.create({
    data: { conversationId: conversation.id, senderId: workerId, appointmentRequestId: appointmentRequest.id },
  });

  res.status(201).json(appointmentRequest);
}

export async function confirmAppointment(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const appointmentRequest = await prisma.appointmentRequest.findUnique({
    where: { id },
    include: { jobOffer: { include: { jobPost: true } } },
  });

  if (!appointmentRequest) {
    res.status(404).json({ error: 'Appointment request not found' });
    return;
  }

  const { jobOffer } = appointmentRequest;
  const { jobPost } = jobOffer;

  if (jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can confirm an appointment' });
    return;
  }

  if (appointmentRequest.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot confirm an appointment request with status ${appointmentRequest.status}` });
    return;
  }

  const alreadyConfirmed = await prisma.appointmentRequest.findFirst({
    where: { jobOfferId: jobOffer.id, status: 'CONFIRMED' },
  });
  if (alreadyConfirmed) {
    res.status(409).json({ error: 'This offer already has a confirmed appointment' });
    return;
  }

  const [confirmed, booking] = await prisma.$transaction([
    prisma.appointmentRequest.update({ where: { id }, data: { status: 'CONFIRMED' } }),
    prisma.booking.create({
      data: {
        clientId: jobPost.clientId,
        workerId: jobOffer.workerId,
        scheduledAt: appointmentRequest.proposedStartTime,
        address: appointmentRequest.proposedAddress,
        description: `${jobPost.title}\n\n${jobPost.description}`,
      },
    }),
  ]);

  res.status(200).json({ appointmentRequest: confirmed, booking });
}
```

- [ ] **Step 4: Wire up the routes**

Modify `backend/src/routes/offers.routes.ts` to its final form:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { acceptOffer, declineOffer } from '../controllers/jobOffers.controller';
import { proposeAppointment } from '../controllers/appointments.controller';

export const offersRouter = Router();

offersRouter.post('/:id/accept', requireAuth, asyncHandler(acceptOffer));
offersRouter.post('/:id/decline', requireAuth, asyncHandler(declineOffer));
offersRouter.post('/:id/appointment', requireAuth, asyncHandler(proposeAppointment));
```

Create `backend/src/routes/appointments.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { confirmAppointment } from '../controllers/appointments.controller';

export const appointmentsRouter = Router();

appointmentsRouter.post('/:id/confirm', requireAuth, asyncHandler(confirmAppointment));
```

Modify `backend/src/app.ts`: add the import —

```ts
import { appointmentsRouter } from './routes/appointments.routes';
```

— and mount it:

```ts
  app.use('/api/appointments', appointmentsRouter);
```

- [ ] **Step 5: Render the appointment card in chat**

Modify `backend/src/controllers/chat.controller.ts`. In `listConversations`, find the `messages` include (now including `jobOffer` from Task 2):

```ts
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true } },
```

Replace with:

```ts
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true, appointmentRequest: true } },
```

Then find the `lastMessage` shape (now including `jobOffer` from Task 2):

```ts
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

Replace with:

```ts
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              appointmentRequest: lastMessage.appointmentRequest,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

In `listMessages`, find (now including `jobOffer` from Task 2):

```ts
  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: { jobOffer: true },
  });
```

Replace with:

```ts
  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: { jobOffer: true, appointmentRequest: true },
  });
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `npx jest tests/jobPosts.test.ts`
Expected: PASS (30 tests — 24 from Tasks 1–2 plus 6 new)

- [ ] **Step 7: Run the full suite**

Run: `npm test`
Expected: PASS (218 tests — 212 existing + 6 new)

- [ ] **Step 8: Commit**

```bash
git add backend/src/controllers/appointments.controller.ts backend/src/routes/offers.routes.ts backend/src/routes/appointments.routes.ts backend/src/app.ts backend/src/controllers/chat.controller.ts backend/tests/jobPosts.test.ts
git commit -m "feat: add appointment propose/confirm endpoints, bridging into Booking"
```
