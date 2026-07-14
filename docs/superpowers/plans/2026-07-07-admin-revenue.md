# Admin Revenue Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let an admin see subscription revenue at a glance (MRR, subscriber counts, monthly revenue history) and browse the underlying transaction history — the fourth slice of the Admin Backend, per the Admin design's "Revenue & Subscriptions" screen.

**Architecture:** Three new, entirely read-only admin endpoints in the existing `admin.controller.ts`/`admin.routes.ts`, reusing `requireAuth` + `requireAdminAuth`. All three derive their numbers from data that already exists (`WorkerProfile.subscriptionStatus`/`currentPeriodEnd` and `Invoice.amount`/`status`/`createdAt`, both from the already-merged Worker Subscription plan) — no schema change, no migration. Nothing in this plan writes to any model.

**Tech Stack:** TypeScript, Express, Prisma + PostgreSQL (Neon), Jest + Supertest (tests hit the real Neon DB, per project convention).

## Global Constraints

- **This plan is read-only.** All three endpoints are `GET`. No task in this plan creates, updates, or deletes any row in any model.
- **MRR is computed from the flat subscription fee, not summed from invoice history.** The business model is a flat $5/month per active worker — `mrr = activeSubscriberCount * 5`. This is a deliberate choice over summing historical `Invoice.amount` values, which would introduce noise from any past price changes or partial-period charges and doesn't match what "Monthly Recurring Revenue" means as a forward-looking metric.
- **No churn rate, no period-over-period trend comparisons ("↑8% vs last month"), no revenue forecasting ("Projected next month").** The Admin design mockup shows all three, but none are honestly computable from this schema: there is no historical snapshot table recording subscriber counts at past points in time, so any churn-rate or trend number this plan produced would be fabricated, not derived. This is a deliberate, documented gap — a future plan could add point-in-time snapshots if these metrics become a real requirement, but this plan does not guess at them.
- **No refund tracking.** `InvoiceStatus` only has `PAID`/`FAILED` (from the Worker Subscription plan) — there is no `REFUNDED` value and no Stripe webhook handler for refund events anywhere in this codebase. The design mockup's "↩ Refunded" transaction status has no backing data source and is not represented by this plan's endpoints.
- **No CSV export.** Matches the same deliberately-out-of-scope decision made in the Admin Worker Verification plan.
- **The monthly revenue history endpoint uses real data.** Unlike the excluded trend/forecast metrics above, grouping `Invoice.createdAt`/`amount` by calendar month for `PAID` invoices IS a straightforward, honest aggregation of data that already exists from real Stripe webhook activity — this is included.
- **The API returns raw numbers, not display strings or labels.** No "Pro Monthly" / "Trial → Pro" style formatted plan labels are produced by any endpoint — there is only one plan in this business model ($5/month flat), so a "plan" field would carry no information; the (not-yet-built) admin frontend can hardcode any such label itself.

---

### Task 1: Revenue summary endpoint

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Produces: `GET /api/admin/revenue/summary` returning `{ mrr, activeSubscribers, trialingSubscribers, pastDueSubscribers, cancelledSubscribers, totalWorkers, arpu, trialsExpiringThisWeek }` (all plain numbers).

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts` (reuse the file's existing `adminEmail`, `createAdminAndToken`, `getPlumbingCategoryId`):

```ts
describe('GET /api/admin/revenue/summary', () => {
  const workerEmail = 'revenue-summary-worker@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: workerEmail } });
  });

  it('increases activeSubscribers and mrr by the flat fee when a worker becomes active', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Summary Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    await prisma.workerProfile.update({
      where: { userId: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.activeSubscribers).toBe(before.body.activeSubscribers + 1);
    expect(after.body.mrr).toBe(before.body.mrr + after.body.arpu);
    expect(after.body.totalWorkers).toBe(before.body.totalWorkers + 1);
  }, 15000);

  it('counts a trialing worker with a currentPeriodEnd within 7 days as expiring this week', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Trial Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    const soonExpiry = new Date(Date.now() + 3 * 24 * 60 * 60 * 1000);
    await prisma.workerProfile.update({
      where: { userId: signup.body.user.id },
      data: { subscriptionStatus: 'TRIALING', currentPeriodEnd: soonExpiry },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.trialingSubscribers).toBe(before.body.trialingSubscribers + 1);
    expect(after.body.trialsExpiringThisWeek).toBe(before.body.trialsExpiringThisWeek + 1);
  }, 15000);

  it('does not count a trialing worker expiring in 30 days as expiring this week', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Far Trial Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    const farExpiry = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
    await prisma.workerProfile.update({
      where: { userId: signup.body.user.id },
      data: { subscriptionStatus: 'TRIALING', currentPeriodEnd: farExpiry },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.trialingSubscribers).toBe(before.body.trialingSubscribers + 1);
    expect(after.body.trialsExpiringThisWeek).toBe(before.body.trialsExpiringThisWeek);
  }, 15000);

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/summary');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "GET /api/admin/revenue/summary" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
const ARPU = 5;

export async function getRevenueSummary(req: AuthenticatedRequest, res: Response): Promise<void> {
  const [activeSubscribers, trialingSubscribers, pastDueSubscribers, cancelledSubscribers, totalWorkers, trialsExpiringThisWeek] =
    await Promise.all([
      prisma.workerProfile.count({ where: { subscriptionStatus: 'ACTIVE' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'TRIALING' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'PAST_DUE' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'CANCELLED' } }),
      prisma.workerProfile.count(),
      prisma.workerProfile.count({
        where: {
          subscriptionStatus: 'TRIALING',
          currentPeriodEnd: { lte: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000) },
        },
      }),
    ]);

  res.status(200).json({
    mrr: activeSubscribers * ARPU,
    activeSubscribers,
    trialingSubscribers,
    pastDueSubscribers,
    cancelledSubscribers,
    totalWorkers,
    arpu: ARPU,
    trialsExpiringThisWeek,
  });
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
  createCategory,
  updateCategory,
  hideCategory,
  showCategory,
  listCategoriesWithStats,
  getRevenueSummary,
} from '../controllers/admin.controller';

export const adminRouter = Router();

adminRouter.get('/workers/verifications', requireAuth, requireAdminAuth, listWorkerVerifications);
adminRouter.post('/workers/:userId/approve', requireAuth, requireAdminAuth, approveWorkerVerification);
adminRouter.post('/workers/:userId/reject', requireAuth, requireAdminAuth, rejectWorkerVerification);
adminRouter.post('/users/:userId/suspend', requireAuth, requireAdminAuth, suspendUser);
adminRouter.post('/users/:userId/unsuspend', requireAuth, requireAdminAuth, unsuspendUser);
adminRouter.get('/users/workers', requireAuth, requireAdminAuth, listWorkers);
adminRouter.get('/users/clients', requireAuth, requireAdminAuth, listClients);
adminRouter.post('/categories', requireAuth, requireAdminAuth, createCategory);
adminRouter.patch('/categories/:id', requireAuth, requireAdminAuth, updateCategory);
adminRouter.post('/categories/:id/hide', requireAuth, requireAdminAuth, hideCategory);
adminRouter.post('/categories/:id/show', requireAuth, requireAdminAuth, showCategory);
adminRouter.get('/categories', requireAuth, requireAdminAuth, listCategoriesWithStats);
adminRouter.get('/revenue/summary', requireAuth, requireAdminAuth, getRevenueSummary);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin revenue summary endpoint"
```

---

### Task 2: Monthly revenue history endpoint

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Produces: `GET /api/admin/revenue/monthly` returning `{ months: [{ month: 'YYYY-MM', revenue: number }] }`, sorted ascending by month, one entry per calendar month that has at least one `PAID` invoice.

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('GET /api/admin/revenue/monthly', () => {
  const workerEmail = 'revenue-monthly-worker@example.com';

  afterEach(async () => {
    await prisma.invoice.deleteMany({
      where: { stripeInvoiceId: { in: ['test_inv_monthly_1', 'test_inv_monthly_2', 'test_inv_monthly_failed'] } },
    });
    await prisma.user.deleteMany({ where: { email: workerEmail } });
  });

  it('groups paid invoice revenue by calendar month', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Monthly Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerProfileId: profile.body.id,
        stripeInvoiceId: 'test_inv_monthly_1',
        amount: 5,
        status: 'PAID',
        createdAt: new Date('2020-01-15T00:00:00.000Z'),
      },
    });
    await prisma.invoice.create({
      data: {
        workerProfileId: profile.body.id,
        stripeInvoiceId: 'test_inv_monthly_2',
        amount: 5,
        status: 'PAID',
        createdAt: new Date('2020-01-20T00:00:00.000Z'),
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const jan2020 = response.body.months.find((m: { month: string }) => m.month === '2020-01');
    expect(jan2020).toBeDefined();
    expect(jan2020.revenue).toBe(10);
  }, 15000);

  it('excludes failed invoices from monthly totals', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Monthly Failed Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerProfileId: profile.body.id,
        stripeInvoiceId: 'test_inv_monthly_failed',
        amount: 5,
        status: 'FAILED',
        createdAt: new Date('2020-02-15T00:00:00.000Z'),
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const feb2020 = response.body.months.find((m: { month: string }) => m.month === '2020-02');
    expect(feb2020).toBeUndefined();
  }, 15000);

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/monthly');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "GET /api/admin/revenue/monthly" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function getMonthlyRevenue(req: AuthenticatedRequest, res: Response): Promise<void> {
  const invoices = await prisma.invoice.findMany({
    where: { status: 'PAID' },
    select: { amount: true, createdAt: true },
    orderBy: { createdAt: 'asc' },
  });

  const revenueByMonth = new Map<string, number>();
  for (const invoice of invoices) {
    const month = invoice.createdAt.toISOString().slice(0, 7);
    revenueByMonth.set(month, (revenueByMonth.get(month) ?? 0) + Number(invoice.amount));
  }

  const months = Array.from(revenueByMonth.entries())
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([month, revenue]) => ({ month, revenue }));

  res.status(200).json({ months });
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the route:

```ts
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
  listWorkers,
  listClients,
  createCategory,
  updateCategory,
  hideCategory,
  showCategory,
  listCategoriesWithStats,
  getRevenueSummary,
  getMonthlyRevenue,
} from '../controllers/admin.controller';
```

and add, after the `revenue/summary` line:

```ts
adminRouter.get('/revenue/monthly', requireAuth, requireAdminAuth, getMonthlyRevenue);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin monthly revenue history endpoint"
```

---

### Task 3: Transaction history endpoint

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Produces: `GET /api/admin/revenue/transactions` returning `{ transactions: [{ id, amount, status, createdAt, workerProfile: { trade, user: { fullName } } }], page, limit }`, optionally filtered by `?status=PAID|FAILED`.

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('GET /api/admin/revenue/transactions', () => {
  const workerEmail = 'revenue-transactions-worker@example.com';

  afterEach(async () => {
    await prisma.invoice.deleteMany({
      where: { stripeInvoiceId: { in: ['test_inv_txn_paid', 'test_inv_txn_failed'] } },
    });
    await prisma.user.deleteMany({ where: { email: workerEmail } });
  });

  it('lists transactions with the associated worker name and trade', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Transaction Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerProfileId: profile.body.id,
        stripeInvoiceId: 'test_inv_txn_paid',
        amount: 5,
        status: 'PAID',
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/transactions')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.transactions.find(
      (t: { workerProfile: { user: { fullName: string } } }) =>
        t.workerProfile.user.fullName === 'Revenue Transaction Worker',
    );
    expect(found).toBeDefined();
    expect(found.workerProfile.trade).toBe('Master Plumber');
    expect(Number(found.amount)).toBe(5);
    expect(found.status).toBe('PAID');
  }, 15000);

  it('filters transactions by status', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Failed Transaction Worker',
    });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerProfileId: profile.body.id,
        stripeInvoiceId: 'test_inv_txn_failed',
        amount: 5,
        status: 'FAILED',
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/transactions?status=FAILED')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.transactions.map(
      (t: { workerProfile: { user: { fullName: string } } }) => t.workerProfile.user.fullName,
    );
    expect(names).toContain('Revenue Failed Transaction Worker');
    expect(response.body.transactions.every((t: { status: string }) => t.status === 'FAILED')).toBe(true);
  }, 15000);

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/revenue/transactions')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/transactions');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "GET /api/admin/revenue/transactions" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function listTransactions(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status = statusParam === 'PAID' || statusParam === 'FAILED' ? statusParam : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const transactions = await prisma.invoice.findMany({
    where: status ? { status } : {},
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      amount: true,
      status: true,
      createdAt: true,
      workerProfile: { select: { trade: true, user: { select: { fullName: true } } } },
    },
  });

  res.status(200).json({ transactions, page, limit });
}
```

In `backend/src/routes/admin.routes.ts`, update the import and add the route:

```ts
import {
  listWorkerVerifications,
  approveWorkerVerification,
  rejectWorkerVerification,
  suspendUser,
  unsuspendUser,
  listWorkers,
  listClients,
  createCategory,
  updateCategory,
  hideCategory,
  showCategory,
  listCategoriesWithStats,
  getRevenueSummary,
  getMonthlyRevenue,
  listTransactions,
} from '../controllers/admin.controller';
```

and add, after the `revenue/monthly` line:

```ts
adminRouter.get('/revenue/transactions', requireAuth, requireAdminAuth, listTransactions);
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin transaction history endpoint"
```

---

## Final Verification

After all 3 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (141 existing + roughly 13 new from this plan) to pass. If a single, unrelated `GET /api/admin/workers/verifications` failure appears on a full-suite run, retry once before treating it as a real regression — this project has a documented, pre-existing, cross-suite Neon DB flake on that specific endpoint, unrelated to any of this plan's changes.
2. Confirm this plan introduced no schema/migration changes: `git diff main...HEAD -- backend/prisma/schema.prisma backend/prisma/migrations` should be empty.
3. Confirm no route under `/api/admin` skips `requireAuth`/`requireAdminAuth`: `grep -n "adminRouter\." backend/src/routes/admin.routes.ts` — every line should include both middlewares.
4. Confirm this plan is entirely additive and read-only: `git diff main...HEAD --name-only` should list only `admin.controller.ts`, `admin.routes.ts`, the test file, and this plan doc — no controller other than `admin.controller.ts` should appear, and no `.create`/`.update`/`.delete` call on any model should appear anywhere in the diff's production code.
