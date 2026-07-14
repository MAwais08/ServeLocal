# Admin User Management Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let an admin list all workers and clients (searchable, filterable, paginated) and suspend/unsuspend any non-admin account — the second slice of the Admin Backend, per the Admin design's "User Management" screen.

**Architecture:** A new `User.suspended` boolean field (default `false`) backs the suspend/unsuspend actions. Two new list endpoints (`GET /api/admin/users/workers`, `GET /api/admin/users/clients`) live in the existing `admin.controller.ts`/`admin.routes.ts` alongside the Worker Verification endpoints, reusing `requireAuth` + `requireAdminAuth`. Suspending an account blocks future logins (checked in `auth.controller.ts`'s `login`) and — for workers — hides them from public search/profile, extending the `VISIBLE_SUBSCRIPTION_STATUSES` gating added by the just-merged Subscription Visibility Gating plan. An already-issued JWT for a user suspended mid-session is NOT invalidated (same accepted-risk shape this project already documents for admin role revocation) — this is a deliberate, documented scope boundary, not an oversight.

**Tech Stack:** TypeScript, Express, Prisma + PostgreSQL (Neon), Zod, Jest + Supertest (tests hit the real Neon DB, per project convention).

## Global Constraints

- **Admins can never be suspended.** The suspend endpoint must reject (400) any attempt to suspend a user whose `role` is `ADMIN`. The two list endpoints only ever query `role: 'WORKER'` / `role: 'CLIENT'` respectively, so admin accounts never appear in either list by construction.
- **Suspending blocks future logins, not existing sessions.** `login` in `auth.controller.ts` must reject a suspended user's login attempt with 403 — but ONLY after verifying the password matches (checking suspension before password verification would leak "this email is suspended" to someone who doesn't know the password). An already-issued JWT for that user remains valid until its natural 7-day expiry; this plan does not add token revocation.
- **Suspending a worker hides them from discovery, not their existing relationships.** A suspended worker must disappear from `GET /api/workers/search` and return 404 from `GET /api/workers/profile/:userId` (reusing the pattern from the Subscription Visibility Gating plan), but existing bookings, reviews, and favourites involving that worker are completely unaffected — this plan does not touch `bookings.controller.ts`, `reviews.controller.ts`, or `favourites.controller.ts` at all.
- **No automatic booking cancellation on suspend.** Suspending a client or worker does not cancel, modify, or otherwise touch any existing `Booking` row. Out of scope.
- **No `reason` field for suspension.** The Admin design's User Management screen has no reason-entry UI for the Suspend action (confirmed by driving the actual prototype) — don't add one speculatively.
- **The API returns raw data, not display strings.** `subscriptionStatus`/`currentPeriodEnd` are returned as-is on the worker list; computing a display string like "Trial · 12 days left" is presentation logic for the (not-yet-built) admin frontend, not this backend.
- **Two known, deliberate gaps vs. the design mockup (not bugs to "fix"):** the mockup's client "Location" column has no backing data in the schema (`User` has no location/city field, and adding one is a signup-flow change out of scope here); the mockup's "+ Invite Worker" button has no backing invite-flow endpoint in this codebase. Both are left out of the API response/surface entirely.
- **`PUBLIC_WORKER_SELECT` must not be modified**, same as every prior plan touching `workers.controller.ts` — Task 4 extends the `where`/select shape at call sites only.

---

### Task 1: `User.suspended` field, suspend/unsuspend endpoints, and login gate

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/tests/admin.test.ts`
- Modify: `backend/tests/auth.test.ts`

**Interfaces:**
- Produces: `User.suspended: Boolean` (default `false`) on the Prisma schema — Tasks 2, 3, and 4 all read this field.
- Produces: `POST /api/admin/users/:userId/suspend` and `POST /api/admin/users/:userId/unsuspend`, each returning `{ id, email, fullName, role, suspended }`.

- [ ] **Step 1: Add the schema field**

In `backend/prisma/schema.prisma`, change the `User` model from:

```prisma
model User {
  id            String   @id @default(uuid())
  email         String   @unique
  passwordHash  String
  fullName      String
  phone         String?  @unique
  phoneVerified Boolean  @default(false)
  role          UserRole @default(CLIENT)
  avatarUrl     String?
  createdAt     DateTime @default(now())
  updatedAt     DateTime @updatedAt
```

to:

```prisma
model User {
  id            String   @id @default(uuid())
  email         String   @unique
  passwordHash  String
  fullName      String
  phone         String?  @unique
  phoneVerified Boolean  @default(false)
  role          UserRole @default(CLIENT)
  avatarUrl     String?
  suspended     Boolean  @default(false)
  createdAt     DateTime @default(now())
  updatedAt     DateTime @updatedAt
```

Run: `cd backend && npx prisma migrate dev --name add_user_suspended`
Expected: creates a new migration in `prisma/migrations/`, applies it, regenerates the Prisma client.

If `npx prisma migrate dev` fails because no TTY is available in your shell, use this fallback (a documented, working pattern on this project):
1. Run `npx prisma migrate dev --name add_user_suspended --create-only` (creates the migration file without needing a TTY prompt), inspect the generated SQL in the new `prisma/migrations/<timestamp>_add_user_suspended/migration.sql` file to confirm it's `ALTER TABLE "users" ADD COLUMN "suspended" BOOLEAN NOT NULL DEFAULT false;`, then run `npx prisma migrate deploy` to apply it, then `npx prisma generate`.
2. Verify with `npx prisma migrate status` and by checking `node_modules/.prisma/client/index.d.ts` for a `suspended` field on the `User` type.

- [ ] **Step 2: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts` (reuse the file's existing `adminEmail`, `workerEmail`, `createAdminAndToken`, `getPlumbingCategoryId`):

```ts
describe('POST /api/admin/users/:userId/suspend', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it('suspends a user account', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Suspend Target',
    });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/suspend`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.suspended).toBe(true);
  });

  it('returns 404 for a nonexistent user', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/users/00000000-0000-0000-0000-000000000000/suspend')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects suspending an admin account', async () => {
    const adminToken = await createAdminAndToken();
    const targetAdminEmail = 'admin-suspend-target@example.com';

    try {
      const targetSignup = await request(app).post('/api/auth/signup').send({
        email: targetAdminEmail,
        password: 'supersecret123',
        fullName: 'Other Admin',
      });
      await prisma.user.update({ where: { email: targetAdminEmail }, data: { role: 'ADMIN' } });

      const response = await request(app)
        .post(`/api/admin/users/${targetSignup.body.user.id}/suspend`)
        .set('Authorization', `Bearer ${adminToken}`);

      expect(response.status).toBe(400);
    } finally {
      await prisma.user.deleteMany({ where: { email: targetAdminEmail } });
    }
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/suspend`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/users/:userId/unsuspend', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it('unsuspends a previously suspended user account', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Unsuspend Target',
    });
    await prisma.user.update({ where: { id: workerSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/unsuspend`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.suspended).toBe(false);
  });

  it('returns 404 for a nonexistent user', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/users/00000000-0000-0000-0000-000000000000/unsuspend')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/unsuspend`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});
```

Add to the end of the `describe('POST /api/auth/login', ...)` block in `backend/tests/auth.test.ts` (reuses that block's existing `beforeEach`/`afterEach` fixture, `login-test@example.com`):

```ts
  it('rejects login for a suspended account', async () => {
    await prisma.user.update({ where: { email: 'login-test@example.com' }, data: { suspended: true } });

    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(403);
  });
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts tests/auth.test.ts --verbose`
Expected: FAIL — the new admin tests 404 (routes don't exist yet), and the login test gets 200 instead of 403 (no suspension check yet).

- [ ] **Step 4: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function suspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }
  if (user.role === 'ADMIN') {
    res.status(400).json({ error: 'Cannot suspend an admin account' });
    return;
  }

  const updated = await prisma.user.update({
    where: { id: userId },
    data: { suspended: true },
    select: { id: true, email: true, fullName: true, role: true, suspended: true },
  });

  res.status(200).json(updated);
}

export async function unsuspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  const updated = await prisma.user.update({
    where: { id: userId },
    data: { suspended: false },
    select: { id: true, email: true, fullName: true, role: true, suspended: true },
  });

  res.status(200).json(updated);
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the two routes:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
} from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, rejectWorkerVerification);
adminRouter.post('/users/:userId/suspend', requireAuth, requireAdminAuth, suspendUser);
adminRouter.post('/users/:userId/unsuspend', requireAuth, requireAdminAuth, unsuspendUser);
```

In `backend/src/controllers/auth.controller.ts`, change the `login` function from:

```ts
  const user = await prisma.user.findUnique({ where: { email } });
  if (!user) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const passwordMatches = await bcrypt.compare(password, user.passwordHash);
  if (!passwordMatches) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const token = signToken({ userId: user.id, role: user.role });
```

to:

```ts
  const user = await prisma.user.findUnique({ where: { email } });
  if (!user) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const passwordMatches = await bcrypt.compare(password, user.passwordHash);
  if (!passwordMatches) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  if (user.suspended) {
    res.status(403).json({ error: 'This account has been suspended' });
    return;
  }

  const token = signToken({ userId: user.id, role: user.role });
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts tests/auth.test.ts --verbose`
Expected: PASS (all tests in both files)

- [ ] **Step 6: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/src/controllers/auth.controller.ts backend/tests/admin.test.ts backend/tests/auth.test.ts
git commit -m "feat: add user suspend/unsuspend and block login for suspended accounts"
```

---

### Task 2: Admin list-workers endpoint

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: `User.suspended` from Task 1.
- Produces: `GET /api/admin/users/workers` returning `{ workers: [{ id, email, fullName, createdAt, suspended, jobCount, workerProfile: { trade, subscriptionStatus, currentPeriodEnd } | null }], page, limit }`.

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('GET /api/admin/users/workers', () => {
  const searchWorkerEmail = 'admin-search-worker@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail, searchWorkerEmail] } } });
  });

  it('lists workers with their trade, subscription status, and job count', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'List Target Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .get('/api/admin/users/workers')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.workers.find(
      (w: { email: string }) => w.email === workerEmail,
    );
    expect(found).toBeDefined();
    expect(found.workerProfile.trade).toBe('Master Plumber');
    expect(found.workerProfile.subscriptionStatus).toBe('INACTIVE');
    expect(found.jobCount).toBe(0);
    expect(found.suspended).toBe(false);
  }, 15000);

  it('filters workers by subscription status', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Active Sub Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });
    await prisma.workerProfile.update({
      where: { userId: workerSignup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app)
      .get('/api/admin/users/workers?status=ACTIVE')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Active Sub Worker');
  }, 15000);

  it('filters workers by suspended=true', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Suspended List Worker',
    });
    await prisma.user.update({ where: { id: workerSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .get('/api/admin/users/workers?suspended=true')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Suspended List Worker');
  });

  it('searches workers by name or email', async () => {
    const adminToken = await createAdminAndToken();
    await request(app).post('/api/auth/signup').send({
      email: searchWorkerEmail,
      password: 'supersecret123',
      fullName: 'Zebra Findme',
    });

    const response = await request(app)
      .get('/api/admin/users/workers?search=Zebra')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Zebra Findme');
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/users/workers')
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/users/workers');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "GET /api/admin/users/workers" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function listWorkers(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status =
    statusParam === 'INACTIVE' ||
    statusParam === 'TRIALING' ||
    statusParam === 'ACTIVE' ||
    statusParam === 'PAST_DUE' ||
    statusParam === 'CANCELLED'
      ? statusParam
      : undefined;

  const suspendedParam = req.query.suspended;
  const suspended = suspendedParam === 'true' ? true : suspendedParam === 'false' ? false : undefined;

  const search = typeof req.query.search === 'string' ? req.query.search : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where = {
    role: 'WORKER' as const,
    ...(suspended !== undefined ? { suspended } : {}),
    ...(status ? { workerProfile: { subscriptionStatus: status } } : {}),
    ...(search
      ? {
          OR: [
            { fullName: { contains: search, mode: 'insensitive' as const } },
            { email: { contains: search, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const workers = await prisma.user.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      email: true,
      fullName: true,
      createdAt: true,
      suspended: true,
      workerProfile: { select: { trade: true, subscriptionStatus: true, currentPeriodEnd: true } },
      _count: { select: { bookingsAsWorker: true } },
    },
  });

  const workersWithJobCount = workers.map(({ _count, ...worker }) => ({
    ...worker,
    jobCount: _count.bookingsAsWorker,
  }));

  res.status(200).json({ workers: workersWithJobCount, page, limit });
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
  listWorkers,
} from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, rejectWorkerVerification);
adminRouter.post('/users/:userId/suspend', requireAuth, requireAdminAuth, suspendUser);
adminRouter.post('/users/:userId/unsuspend', requireAuth, requireAdminAuth, unsuspendUser);
adminRouter.get('/users/workers', requireAuth, requireAdminAuth, listWorkers);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoint to list workers"
```

---

### Task 3: Admin list-clients endpoint

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: `User.suspended` from Task 1.
- Produces: `GET /api/admin/users/clients` returning `{ clients: [{ id, email, fullName, createdAt, suspended, bookingCount }], page, limit }`.

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('GET /api/admin/users/clients', () => {
  const clientEmail = 'admin-list-client@example.com';
  const searchClientEmail = 'admin-search-client@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, clientEmail, searchClientEmail] } } });
  });

  it('lists clients with their booking count', async () => {
    const adminToken = await createAdminAndToken();
    await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'List Target Client',
    });

    const response = await request(app)
      .get('/api/admin/users/clients')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.clients.find(
      (c: { email: string }) => c.email === clientEmail,
    );
    expect(found).toBeDefined();
    expect(found.bookingCount).toBe(0);
    expect(found.suspended).toBe(false);
  });

  it('filters clients by suspended=true', async () => {
    const adminToken = await createAdminAndToken();
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Suspended List Client',
    });
    await prisma.user.update({ where: { id: clientSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .get('/api/admin/users/clients?suspended=true')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.clients.map((c: { fullName: string }) => c.fullName);
    expect(names).toContain('Suspended List Client');
  });

  it('searches clients by name or email', async () => {
    const adminToken = await createAdminAndToken();
    await request(app).post('/api/auth/signup').send({
      email: searchClientEmail,
      password: 'supersecret123',
      fullName: 'Yankee Findme',
    });

    const response = await request(app)
      .get('/api/admin/users/clients?search=Yankee')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.clients.map((c: { fullName: string }) => c.fullName);
    expect(names).toContain('Yankee Findme');
  });

  it('rejects a non-admin user with 403', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/users/clients')
      .set('Authorization', `Bearer ${clientSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/users/clients');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "GET /api/admin/users/clients" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function listClients(req: AuthenticatedRequest, res: Response): Promise<void> {
  const suspendedParam = req.query.suspended;
  const suspended = suspendedParam === 'true' ? true : suspendedParam === 'false' ? false : undefined;

  const search = typeof req.query.search === 'string' ? req.query.search : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where = {
    role: 'CLIENT' as const,
    ...(suspended !== undefined ? { suspended } : {}),
    ...(search
      ? {
          OR: [
            { fullName: { contains: search, mode: 'insensitive' as const } },
            { email: { contains: search, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const clients = await prisma.user.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      email: true,
      fullName: true,
      createdAt: true,
      suspended: true,
      _count: { select: { bookingsAsClient: true } },
    },
  });

  const clientsWithBookingCount = clients.map(({ _count, ...client }) => ({
    ...client,
    bookingCount: _count.bookingsAsClient,
  }));

  res.status(200).json({ clients: clientsWithBookingCount, page, limit });
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
  listWorkers,
  listClients,
} from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, rejectWorkerVerification);
adminRouter.post('/users/:userId/suspend', requireAuth, requireAdminAuth, suspendUser);
adminRouter.post('/users/:userId/unsuspend', requireAuth, requireAdminAuth, unsuspendUser);
adminRouter.get('/users/workers', requireAuth, requireAdminAuth, listWorkers);
adminRouter.get('/users/clients', requireAuth, requireAdminAuth, listClients);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoint to list clients"
```

---

### Task 4: Hide suspended workers from public search and profile

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `User.suspended` from Task 1, `VISIBLE_SUBSCRIPTION_STATUSES` from the merged Subscription Visibility Gating plan (already in `workers.controller.ts`) — reused, not redeclared.

- [ ] **Step 1: Write the failing tests**

Add these two tests to the `describe('GET /api/workers/search', ...)` block in `backend/tests/workers.test.ts`:

```ts
  it('excludes a suspended worker from search results even with an active subscription', async () => {
    const suspendedEmail = 'suspended-active-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();
      const signup = await request(app).post('/api/auth/signup').send({
        email: suspendedEmail,
        password: 'supersecret123',
        fullName: 'Suspended Active Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${signup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.workerProfile.update({
        where: { userId: signup.body.user.id },
        data: { subscriptionStatus: 'ACTIVE' },
      });
      await prisma.user.update({ where: { id: signup.body.user.id }, data: { suspended: true } });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).not.toContain('Suspended Active Worker');
    } finally {
      await prisma.user.deleteMany({ where: { email: suspendedEmail } });
    }
  }, 15000);
```

Add this test to the `describe('Worker profile endpoints', ...)` block:

```ts
  it('returns 404 for a suspended worker even with an active subscription', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({ where: { userId }, data: { subscriptionStatus: 'ACTIVE' } });
    await prisma.user.update({ where: { id: userId }, data: { suspended: true } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(404);
  });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/workers.test.ts -t "suspended" --verbose`
Expected: FAIL — both new tests currently return the worker (200 with the worker present in search; 200 instead of 404 for the profile), since neither endpoint checks `User.suspended` yet.

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/workers.controller.ts`, change `searchWorkers`'s `where` object from:

```ts
  const where = {
    subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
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
```

to:

```ts
  const where = {
    subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
    user: { suspended: false },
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
```

Change `getWorkerProfile` from:

```ts
export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: { ...PUBLIC_WORKER_SELECT, subscriptionStatus: true },
  });
  if (!profile || !VISIBLE_SUBSCRIPTION_STATUSES.includes(profile.subscriptionStatus)) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const { subscriptionStatus, ...publicProfile } = profile;

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: userId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...publicProfile,
    avgRating: ratingAgg._avg.rating,
    reviewCount: ratingAgg._count.rating,
  });
}
```

to:

```ts
export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      ...PUBLIC_WORKER_SELECT,
      subscriptionStatus: true,
      user: { select: { fullName: true, avatarUrl: true, suspended: true } },
    },
  });
  if (
    !profile ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(profile.subscriptionStatus) ||
    profile.user.suspended
  ) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const { subscriptionStatus, user, ...publicProfile } = profile;
  const { suspended, ...publicUser } = user;

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: userId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...publicProfile,
    user: publicUser,
    avgRating: ratingAgg._avg.rating,
    reviewCount: ratingAgg._count.rating,
  });
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/workers.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/workers.controller.ts backend/tests/workers.test.ts
git commit -m "feat: hide suspended workers from public search and profile"
```

---

## Final Verification

After all 4 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (99 existing + roughly 21 new from this plan) to pass.
2. Confirm `PUBLIC_WORKER_SELECT` in `workers.controller.ts` is unchanged (still excludes `govIdUrl`/`insuranceDocUrl`) — this plan only extends call-site `select`/`where` shapes, never the constant itself.
3. Confirm no route under `/api/admin` skips `requireAuth`/`requireAdminAuth`: `grep -n "adminRouter\." backend/src/routes/admin.routes.ts` — every line should include both middlewares.
4. Confirm `bookings.controller.ts`, `reviews.controller.ts`, and `favourites.controller.ts` do not appear in this plan's diff at all (`git diff main...HEAD --name-only` should list only `admin.controller.ts`, `admin.routes.ts`, `auth.controller.ts`, `workers.controller.ts`, `schema.prisma`, migration files, and the touched test files).
5. Manually confirm the login-suspension-order requirement: read `login` in `auth.controller.ts` and confirm the `user.suspended` check comes AFTER the `bcrypt.compare` password check, never before.
