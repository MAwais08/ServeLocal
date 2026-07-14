# Subscription Visibility Gating Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Hide a worker from `GET /api/workers/search` and `GET /api/workers/profile/:userId` unless their `WorkerProfile.subscriptionStatus` is `TRIALING` or `ACTIVE` — closing the gap deliberately left open by the Worker Subscription plan.

**Architecture:** Both endpoints live in `backend/src/controllers/workers.controller.ts`. Add one shared constant listing the "visible" `SubscriptionStatus` values. `searchWorkers` adds it to its Prisma `where` clause (server-side filtering, no extra field ever selected). `getWorkerProfile` selects `subscriptionStatus` alongside the existing public fields, checks it, returns 404 if not visible (identical to "not found" — no distinguishable signal that a hidden profile exists), and strips `subscriptionStatus` out of the JSON response before sending it. No schema change: `subscriptionStatus` and the `SubscriptionStatus` enum already exist on `WorkerProfile` from the Worker Subscription plan.

**Tech Stack:** TypeScript, Express, Prisma + PostgreSQL (Neon), Jest + Supertest (tests hit the real Neon DB, per project convention).

## Global Constraints

- **Visible statuses are exactly `TRIALING` and `ACTIVE`.** `INACTIVE` (the default a worker profile is created with, before any Stripe checkout), `PAST_DUE`, and `CANCELLED` are all hidden. This is a deliberate business rule: the platform's only revenue is the $5/month subscription, so a worker must be in a live trial or a paying subscription to be discoverable — a failed/lapsed payment should have a visible, immediate consequence, not a silent grace period.
- **`subscriptionStatus` must never appear in the JSON response body of either public endpoint.** `searchWorkers` already never selects it (only uses it in `where`). `getWorkerProfile` must explicitly strip it before responding — this is the same allowlist discipline `PUBLIC_WORKER_SELECT` already enforces for `govIdUrl`/`insuranceDocUrl`, extended to a new sensitive-ish field.
- **`PUBLIC_WORKER_SELECT` itself must not be modified.** It remains the shared allowlist for both endpoints' non-gating fields. Task 2 selects `subscriptionStatus` as an *additional* field alongside a spread of the constant, in a locally-scoped select object — never by mutating or redefining the constant.
- **This plan does not touch booking creation, favourites, or review endpoints.** A client who already has a relationship with a worker (an existing booking, a favourite) is unaffected — those controllers query `WorkerProfile`/`User` directly by trusted ID and never call `searchWorkers`/`getWorkerProfile` internally. Only the two discovery endpoints named above are in scope, matching exactly what the Worker Subscription plan deferred.
- **No new way to write `subscriptionStatus`.** The Stripe webhook (`handleWebhook` in `subscriptions.controller.ts`) remains the sole writer. This plan only reads the field to gate visibility.
- **No Prisma migration needed.** `subscriptionStatus` and the `SubscriptionStatus` enum (`INACTIVE | TRIALING | ACTIVE | PAST_DUE | CANCELLED`) already exist on `WorkerProfile` from the merged Worker Subscription plan.

---

### Task 1: Gate `searchWorkers` by subscription status

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Produces: `VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[]` (a module-level constant in `workers.controller.ts`) — Task 2 reuses this exact name and import, does not redeclare it.
- `SubscriptionStatus` is imported from `@prisma/client` (already the pattern used in `backend/src/controllers/subscriptions.controller.ts:3`).

- [ ] **Step 1: Write the failing tests**

Add these two tests to the `describe('GET /api/workers/search', ...)` block in `backend/tests/workers.test.ts`, after the existing `'does not leak govIdUrl and insuranceDocUrl on public search endpoint'` test (before its closing `});` for the describe block):

```ts
  it('excludes workers whose subscription is not trialing or active', async () => {
    const inactiveEmail = 'inactive-worker@example.com';
    const pastDueEmail = 'pastdue-worker@example.com';
    const cancelledEmail = 'cancelled-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();

      const inactiveSignup = await request(app).post('/api/auth/signup').send({
        email: inactiveEmail,
        password: 'supersecret123',
        fullName: 'Inactive Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${inactiveSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      // subscriptionStatus defaults to INACTIVE -- no update needed.

      const pastDueSignup = await request(app).post('/api/auth/signup').send({
        email: pastDueEmail,
        password: 'supersecret123',
        fullName: 'Past Due Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${pastDueSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.workerProfile.update({
        where: { userId: pastDueSignup.body.user.id },
        data: { subscriptionStatus: 'PAST_DUE' },
      });

      const cancelledSignup = await request(app).post('/api/auth/signup').send({
        email: cancelledEmail,
        password: 'supersecret123',
        fullName: 'Cancelled Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${cancelledSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.workerProfile.update({
        where: { userId: cancelledSignup.body.user.id },
        data: { subscriptionStatus: 'CANCELLED' },
      });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).not.toContain('Inactive Worker');
      expect(names).not.toContain('Past Due Worker');
      expect(names).not.toContain('Cancelled Worker');
    } finally {
      await prisma.user.deleteMany({
        where: { email: { in: [inactiveEmail, pastDueEmail, cancelledEmail] } },
      });
    }
  }, 15000);

  it('includes workers whose subscription is trialing or active', async () => {
    const trialingEmail = 'trialing-worker@example.com';
    const activeEmail = 'active-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();

      const trialingSignup = await request(app).post('/api/auth/signup').send({
        email: trialingEmail,
        password: 'supersecret123',
        fullName: 'Trialing Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${trialingSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.workerProfile.update({
        where: { userId: trialingSignup.body.user.id },
        data: { subscriptionStatus: 'TRIALING' },
      });

      const activeSignup = await request(app).post('/api/auth/signup').send({
        email: activeEmail,
        password: 'supersecret123',
        fullName: 'Active Worker',
      });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${activeSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.workerProfile.update({
        where: { userId: activeSignup.body.user.id },
        data: { subscriptionStatus: 'ACTIVE' },
      });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).toContain('Trialing Worker');
      expect(names).toContain('Active Worker');
    } finally {
      await prisma.user.deleteMany({ where: { email: { in: [trialingEmail, activeEmail] } } });
    }
  }, 15000);
```

Also update these three existing tests in the same file so they keep passing once search is gated (a freshly created worker profile defaults to `subscriptionStatus: INACTIVE`, which will now be hidden):

In `'filters workers by categoryId'`, change:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
```

to:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({
      where: { userId: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
```

In `'does not leak govIdUrl and insuranceDocUrl on public search endpoint'`, change:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
```

to:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });
    await prisma.workerProfile.update({
      where: { userId: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
```

In `'includes avgRating and reviewCount on a reviewed worker profile'` (inside `describe('Worker profile aggregate rating', ...)`), change:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const workerToken = await loginAndGetToken(ratingWorkerEmail);
```

to:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({
      where: { userId: workerId },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const workerToken = await loginAndGetToken(ratingWorkerEmail);
```

(`workerId` is already defined earlier in that test as `workerSignup.body.user.id` — reuse it, don't redeclare.)

- [ ] **Step 2: Run tests to verify the new ones fail**

Run: `cd backend && npx jest tests/workers.test.ts -t "subscription" --verbose`
Expected: FAIL — `excludes workers whose subscription is not trialing or active` and `includes workers whose subscription is trialing or active` both fail because `searchWorkers` does not yet filter by `subscriptionStatus` (all workers, including `INACTIVE` ones, are returned).

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/workers.controller.ts`, change the import on line 4:

```ts
import { Prisma } from '@prisma/client';
```

to:

```ts
import { Prisma, SubscriptionStatus } from '@prisma/client';
```

Add this constant immediately after the existing `PUBLIC_WORKER_SELECT` block (after line 22, before `const createWorkerProfileSchema = ...`):

```ts
// Statuses that make a worker publicly discoverable. INACTIVE (the default a
// profile is created with, before any Stripe checkout), PAST_DUE, and
// CANCELLED are all deliberately excluded -- a worker must be in a live
// trial or a paying subscription to be found by clients.
const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];
```

In `searchWorkers`, change the `where` object from:

```ts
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
```

to:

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

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/workers.test.ts --verbose`
Expected: PASS (all tests in the file, including the 2 new ones and the 3 updated fixtures)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/workers.controller.ts backend/tests/workers.test.ts
git commit -m "feat: gate worker search results by subscription status"
```

---

### Task 2: Gate `getWorkerProfile` by subscription status

**Files:**
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[]` from Task 1 (already declared module-level in `workers.controller.ts` — do not redeclare).

- [ ] **Step 1: Write the failing tests**

Add these three tests to the `describe('Worker profile endpoints', ...)` block in `backend/tests/workers.test.ts`, after the existing `'fetches a worker profile by userId'` test:

```ts
  it('returns 404 for a worker profile whose subscription is not trialing or active', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    // subscriptionStatus defaults to INACTIVE -- no update needed.

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(404);
  });

  it('returns a worker profile when the subscription is trialing', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({ where: { userId }, data: { subscriptionStatus: 'TRIALING' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.trade).toBe('Master Plumber');
  });

  it('does not leak subscriptionStatus on the public profile endpoint', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({ where: { userId }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.subscriptionStatus).toBeUndefined();
  });
```

Also update the existing `'fetches a worker profile by userId'` test, changing:

```ts
  it('fetches a worker profile by userId', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app).get(`/api/workers/profile/${userId}`);
```

to:

```ts
  it('fetches a worker profile by userId', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({ where: { userId }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);
```

Also update these two tests inside `describe('Worker profile aggregate rating', ...)` so they keep passing:

In `'returns null avgRating and 0 reviewCount for a worker with no reviews'`, change:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerSignup.body.user.id}`);
```

to:

```ts
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.workerProfile.update({
      where: { userId: workerSignup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerSignup.body.user.id}`);
```

In `'does not let a client-directed review pollute a dual-role user\'s own worker rating'`, change:

```ts
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${dualWorkerSignup.body.token}`)
        .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

      // A second worker, who dual-role-worker will book AS A CLIENT.
```

to:

```ts
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${dualWorkerSignup.body.token}`)
        .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
      await prisma.workerProfile.update({
        where: { userId: dualWorkerId },
        data: { subscriptionStatus: 'ACTIVE' },
      });

      // A second worker, who dual-role-worker will book AS A CLIENT.
```

- [ ] **Step 2: Run tests to verify the new ones fail**

Run: `cd backend && npx jest tests/workers.test.ts -t "trialing or active" --verbose`
Expected: FAIL — `returns 404 for a worker profile whose subscription is not trialing or active` fails (currently returns 200, since `getWorkerProfile` doesn't check `subscriptionStatus` yet). `returns a worker profile when the subscription is trialing` passes already (irrelevant to this check, but should not regress).

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/workers.controller.ts`, change `getWorkerProfile` from:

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
    where: { targetId: userId, targetWasWorker: true },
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

to:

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

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/workers.test.ts --verbose`
Expected: PASS (all tests in the file — Task 1's tests plus Task 2's 3 new tests plus the 2 updated fixtures)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/workers.controller.ts backend/tests/workers.test.ts
git commit -m "feat: gate worker profile visibility by subscription status"
```

---

## Final Verification

After both tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (94 existing + 5 new from this plan = 99) to pass.
2. Confirm `PUBLIC_WORKER_SELECT` in `workers.controller.ts` is unchanged in shape (still excludes `govIdUrl`/`insuranceDocUrl`) — this plan only adds a sibling constant and a locally-scoped select spread, never edits the constant itself.
3. Confirm no other controller (`bookings.controller.ts`, `favourites.controller.ts`, `reviews.controller.ts`, `subscriptions.controller.ts`, `admin.controller.ts`) calls `searchWorkers` or `getWorkerProfile` internally (`grep -rn "searchWorkers\|getWorkerProfile" backend/src/controllers` should show only the definitions and the route file) — confirming booking/favourite/review/admin flows are unaffected by this gating.
4. Confirm `subscriptionStatus` never appears in any JSON response from `GET /api/workers/search` or `GET /api/workers/profile/:userId` (covered by the new leak-check test, but worth a manual spot-check via `npx jest tests/workers.test.ts -t "does not leak subscriptionStatus"`).
