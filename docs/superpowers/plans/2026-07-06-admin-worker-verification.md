# Admin Backend — Worker Verification Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a platform admin list workers awaiting verification, and approve or reject their submitted government ID / insurance documents — the first slice of the Admin Backend, matching the approved design's "Worker Verify" screen.

**Architecture:** A new `requireAdminAuth` middleware (chained after the existing `requireAuth`) gates a new `admin` route/controller slice. Admin endpoints reuse the exact same JWT issued by the existing `/api/auth/login` — there is no separate admin login endpoint — `requireAdminAuth` simply checks the JWT's `role` claim is `ADMIN`. This is the first (and, for now, only) admin capability; the design's other six admin sections (Dashboard, User Management, Disputes, Revenue, Categories, Settings) are deliberately out of scope for this plan — see Global Constraints.

**Tech Stack:** Same as the rest of `backend/` — Express, Prisma (Neon Postgres), Jest + Supertest against the real database. No new dependencies.

## Global Constraints

- Only users with `role: 'ADMIN'` may access any `/api/admin/*` route — 401 for unauthenticated requests, 403 for an authenticated non-admin. There is no signup/promotion endpoint that grants `ADMIN` (correctly — this must never be self-service); tests grant it by updating the row directly via Prisma, the same way the approved design's own login screen assumes a pre-provisioned admin account (`admin@servlocal.com`).
- **This is the one sanctioned exception to the "never expose `govIdUrl`/`insuranceDocUrl`" rule** established in the Marketplace Core plan's `PUBLIC_WORKER_SELECT` allowlist. That allowlist exists to protect *public, unauthenticated* endpoints. Admin verification endpoints are authenticated, admin-only, and their entire purpose is to let a human review those exact documents — they must return `govIdUrl`/`insuranceDocUrl` directly. Do not route this plan's admin queries through `PUBLIC_WORKER_SELECT`, and do not weaken that allowlist to accommodate this plan — build a separate, admin-only select.
- TypeScript `strict: true`.
- All HTTP routes live under `/api`.
- **Accepted risk, documented not silently ignored:** `requireAdminAuth` trusts the `role` claim embedded in the JWT at login time (the same trust model the codebase already uses for `req.user.role` elsewhere). If an admin's access were ever revoked in the database, a JWT they already hold remains valid until it expires (`JWT_EXPIRES_IN=7d`). Acceptable for now since there is no admin-revocation endpoint either; revisit if one is ever built.
- **Deliberately out of scope for this plan** (each is either a separate future admin plan, or a documented gap matching CLAUDE.md's existing "known accepted gaps" style):
  - Two-factor authentication. The approved design shows a 2FA step after admin login, but no TOTP/authenticator-app integration exists or is planned yet — treat this the same way Google/Apple Sign-In is already documented as a known gap in `CLAUDE.md`.
  - The design's "BG CHECK" (background check) column/status timeline. It is driven by a third-party background-check provider that doesn't exist in this codebase and isn't being integrated now — admins can see govId/insurance documents and approve/reject overall verification, but there is no background-check field or endpoint in this plan.
  - "In Review" as a distinct status. The design shows Pending/In Review/Approved/Rejected counts; this plan's counts use the real `VerificationStatus` enum values that already exist (`UNSUBMITTED`, `PENDING`, `APPROVED`, `REJECTED`) — "an admin is currently looking at it" isn't persisted state.
  - CSV export and the search box — pure client-side/UI concerns once the list endpoint exists.
  - The other six admin sections (Dashboard, User Management, Disputes, Revenue, Categories, Settings) — separate future plans, one subsystem at a time, matching this project's established pattern.

---

### Task 1: Admin Auth Middleware + List Worker Verifications

**Files:**
- Create: `backend/src/middleware/adminAuth.ts`
- Create: `backend/src/controllers/admin.controller.ts`
- Create: `backend/src/routes/admin.routes.ts`
- Modify: `backend/src/app.ts` (mount the new router)
- Create: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: existing `requireAuth`/`AuthenticatedRequest` (from `backend/src/middleware/auth.ts`), `prisma` singleton. The JWT's `TokenPayload` already includes `role: string` (set at signup/login) — no change needed there.
- Produces: `requireAdminAuth` middleware, meant to be chained directly after `requireAuth` on every admin route. `GET /api/admin/workers/verifications` returning `{ workers: Array<{ id, userId, trade, verificationStatus, govIdUrl, insuranceDocUrl, createdAt, user: { fullName, email }, category: { name } }>, page, limit, counts: Record<string, number> }`. Tasks 2 and 3 reuse the `requireAdminAuth` middleware and the `adminRouter` this task creates.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/admin.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const adminEmail = 'admin-test@example.com';
const workerEmail = 'admin-verify-worker@example.com';

async function createAdminAndToken(): Promise<string> {
  await request(app).post('/api/auth/signup').send({
    email: adminEmail,
    password: 'supersecret123',
    fullName: 'Admin User',
  });
  await prisma.user.update({ where: { email: adminEmail }, data: { role: 'ADMIN' } });
  const login = await request(app).post('/api/auth/login').send({ email: adminEmail, password: 'supersecret123' });
  return login.body.token;
}

async function getPlumbingCategoryId(): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  return category.id;
}

describe('GET /api/admin/workers/verifications', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lists worker profiles for an admin, including sensitive verification documents', async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .get('/api/admin/workers/verifications')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.workers.find((w: { userId: string }) => w.userId === workerSignup.body.user.id);
    expect(found).toBeDefined();
    expect(found.verificationStatus).toBe('UNSUBMITTED');
    expect(found.user.email).toBe(workerEmail);
    expect(found.category.name).toBe('Plumbing');
    expect(response.body.counts).toBeDefined();
  }, 15000);

  it('filters by status', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .get('/api/admin/workers/verifications?status=APPROVED')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(
      response.body.workers.every((w: { verificationStatus: string }) => w.verificationStatus === 'APPROVED')
    ).toBe(true);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });

    const response = await request(app)
      .get('/api/admin/workers/verifications')
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/workers/verifications');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: FAIL — `/api/admin/workers/verifications` returns 404 (no route registered yet).

- [ ] **Step 3: Write minimal implementation**

Create `backend/src/middleware/adminAuth.ts`:

```ts
import { Response, NextFunction } from 'express';
import { AuthenticatedRequest } from './auth';

export function requireAdminAuth(req: AuthenticatedRequest, res: Response, next: NextFunction): void {
  if (req.user?.role !== 'ADMIN') {
    res.status(403).json({ error: 'Admin access required' });
    return;
  }
  next();
}
```

Create `backend/src/controllers/admin.controller.ts`:

```ts
import { Response } from 'express';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

// Admin-only select. Deliberately includes govIdUrl/insuranceDocUrl -- the
// PUBLIC_WORKER_SELECT allowlist in workers.controller.ts exists to protect
// unauthenticated endpoints and must never be reused or weakened for this.
const ADMIN_WORKER_VERIFICATION_SELECT = {
  id: true,
  userId: true,
  trade: true,
  verificationStatus: true,
  govIdUrl: true,
  insuranceDocUrl: true,
  createdAt: true,
  user: { select: { fullName: true, email: true } },
  category: { select: { name: true } },
} as const;

export async function listWorkerVerifications(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status =
    statusParam === 'UNSUBMITTED' ||
    statusParam === 'PENDING' ||
    statusParam === 'APPROVED' ||
    statusParam === 'REJECTED'
      ? statusParam
      : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const [workers, counts] = await Promise.all([
    prisma.workerProfile.findMany({
      where: status ? { verificationStatus: status } : {},
      orderBy: { createdAt: 'asc' },
      skip: (page - 1) * limit,
      take: limit,
      select: ADMIN_WORKER_VERIFICATION_SELECT,
    }),
    prisma.workerProfile.groupBy({
      by: ['verificationStatus'],
      _count: { verificationStatus: true },
    }),
  ]);

  const countsByStatus = Object.fromEntries(counts.map((c) => [c.verificationStatus, c._count.verificationStatus]));

  res.status(200).json({ workers, page, limit, counts: countsByStatus });
}
```

Create `backend/src/routes/admin.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import { listWorkerVerifications } from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
```

In `backend/src/app.ts`, update the imports and add the mount line:

```ts
import express, { Express } from 'express';
import cors from 'cors';
import { authRouter } from './routes/auth.routes';
import { usersRouter } from './routes/users.routes';
import { workersRouter } from './routes/workers.routes';
import { categoriesRouter } from './routes/categories.routes';
import { bookingsRouter } from './routes/bookings.routes';
import { favouritesRouter } from './routes/favourites.routes';
import { subscriptionsRouter } from './routes/subscriptions.routes';
import { handleWebhook } from './controllers/subscriptions.controller';
import { adminRouter } from './routes/admin.routes';

export function createApp(): Express {
  const app = express();

  app.use(cors());

  // Stripe requires the raw, unparsed request body to verify the webhook
  // signature -- this route must be registered before express.json() so
  // req.body arrives as a Buffer, not a parsed object.
  app.post('/api/subscriptions/webhook', express.raw({ type: 'application/json' }), handleWebhook);

  app.use(express.json());

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  app.use('/api/auth', authRouter);
  app.use('/api/users', usersRouter);
  app.use('/api/workers', workersRouter);
  app.use('/api/categories', categoriesRouter);
  app.use('/api/bookings', bookingsRouter);
  app.use('/api/favourites', favouritesRouter);
  app.use('/api/subscriptions', subscriptionsRouter);
  app.use('/api/admin', adminRouter);

  return app;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (4/4)

- [ ] **Step 5: Commit**

```bash
git add backend/src/middleware/adminAuth.ts backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/src/app.ts backend/tests/admin.test.ts
git commit -m "feat: add admin auth middleware and worker-verifications listing"
```

---

### Task 2: Approve a Worker's Verification

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts` (add `approveWorkerVerification`)
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: `requireAdminAuth` from Task 1.
- Produces: `POST /api/admin/workers/:userId/approve` returning the updated `WorkerProfile` (status `APPROVED`).

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('POST /api/admin/workers/:userId/approve', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it("approves a worker's verification", async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });
    const workerUserId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post(`/api/admin/workers/${workerUserId}/approve`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.verificationStatus).toBe('APPROVED');
  }, 15000);

  it('returns 404 for a userId with no worker profile', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/workers/00000000-0000-0000-0000-000000000000/approve')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });

    const response = await request(app)
      .post(`/api/admin/workers/${workerSignup.body.user.id}/approve`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/admin.test.ts -t "POST /api/admin/workers/:userId/approve" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function approveWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const updated = await prisma.workerProfile.update({
    where: { userId },
    data: { verificationStatus: 'APPROVED' },
  });

  res.status(200).json(updated);
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { requireAdminAuth } from '../middleware/adminAuth';
import { listWorkerVerifications, approveWorkerVerification } from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (7/7)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoint to approve a worker's verification"
```

---

### Task 3: Reject a Worker's Verification

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts` (add `rejectWorkerVerification`)
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: `requireAdminAuth` from Task 1.
- Produces: `POST /api/admin/workers/:userId/reject` returning the updated `WorkerProfile` (status `REJECTED`).

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('POST /api/admin/workers/:userId/reject', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it("rejects a worker's verification", async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });
    const workerUserId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post(`/api/admin/workers/${workerUserId}/reject`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.verificationStatus).toBe('REJECTED');
  }, 15000);

  it('returns 404 for a userId with no worker profile', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/workers/00000000-0000-0000-0000-000000000000/reject')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    });

    const response = await request(app)
      .post(`/api/admin/workers/${workerSignup.body.user.id}/reject`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/admin.test.ts -t "POST /api/admin/workers/:userId/reject" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function rejectWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const updated = await prisma.workerProfile.update({
    where: { userId },
    data: { verificationStatus: 'REJECTED' },
  });

  res.status(200).json(updated);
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
} from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, rejectWorkerVerification);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (10/10)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoint to reject a worker's verification"
```

---

## Final Verification

After all 3 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (84 existing + 10 new from this plan) to pass.
2. Confirm no non-admin route accidentally imports `ADMIN_WORKER_VERIFICATION_SELECT` (`grep -rn "ADMIN_WORKER_VERIFICATION_SELECT" backend/src` should show matches only inside `admin.controller.ts`).
3. Confirm `PUBLIC_WORKER_SELECT` in `workers.controller.ts` is unchanged by this plan (`git diff main -- backend/src/controllers/workers.controller.ts` should show no changes) — this plan must not touch the public-endpoint PII protection at all.
4. Confirm every route under `/api/admin` requires both `requireAuth` and `requireAdminAuth` (`grep -n "adminRouter\." backend/src/routes/admin.routes.ts` — every line should include both).
