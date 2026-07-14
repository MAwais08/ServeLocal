# Admin Categories Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let an admin create, edit, and hide/show service categories, with a list view showing worker and job counts per category — the third slice of the Admin Backend, per the Admin design's "Categories" screen.

**Architecture:** A new `Category.active` boolean (default `true`) backs the hide/show toggle. Five new admin endpoints live in the existing `admin.controller.ts`/`admin.routes.ts`, reusing `requireAuth` + `requireAdminAuth`. The existing public `GET /api/categories` (used by clients/workers browsing categories) and `createWorkerProfile`'s categoryId validation both start respecting `active`, so a hidden category disappears from client-facing browsing and can no longer be newly assigned to a worker profile — but existing worker profiles already on a category that later becomes hidden are completely unaffected (matches the precedent set by the Subscription Visibility Gating and Admin User Management plans: hiding gates *new* discoverability, never retroactively touches existing relationships).

**Tech Stack:** TypeScript, Express, Prisma + PostgreSQL (Neon), Zod, Jest + Supertest (tests hit the real Neon DB, per project convention).

## Global Constraints

- **Categories are never hard-deleted.** `Category` has a `workerProfiles WorkerProfile[]` relation — deleting a category with existing worker profiles would either violate the FK or cascade-orphan workers. Hiding (`active: false`) is the only removal mechanism this plan implements.
- **Hiding a category does not retroactively affect existing worker profiles.** A worker already assigned to a category that later becomes hidden keeps their profile and remains searchable exactly as before — this plan does not touch `searchWorkers`'s categoryId filtering, `getWorkerProfile`, `bookings.controller.ts`, `reviews.controller.ts`, or `favourites.controller.ts` at all.
- **Hiding only affects two things:** (1) the public `GET /api/categories` endpoint stops listing it, and (2) `createWorkerProfile` rejects assigning it to a *new* worker profile (same 400 response as a nonexistent `categoryId` — no distinguishable signal that the category exists-but-hidden vs. never existed, matching the privacy-through-uniform-error pattern already established for suspended workers' 404s).
- **The seed script (`backend/prisma/seed.ts`) must keep working unmodified.** Its `upsert`'s `update: category` object only contains `{ name, group, icon, sortOrder }` — it never touches `active`, so re-running the seed does not reset a category admins have hidden.
- **No `reason` field for hiding**, matching the same no-speculative-UI-field discipline as the User Management plan (the design's Categories screen has no reason-entry UI for "Hide", confirmed by driving the actual prototype).
- **The API returns raw counts, not display strings** — `workerCount`/`jobCount` on the admin list are plain numbers; any "5 categories" / "142 workers" grouping-and-labeling is presentation logic for the (not-yet-built) admin frontend.

---

### Task 1: `Category.active` field, admin create + update endpoints

**Files:**
- Modify: `backend/prisma/schema.prisma`
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Produces: `Category.active: Boolean` (default `true`) on the Prisma schema — Tasks 2 and 3 both read this field.
- Produces: `POST /api/admin/categories` (creates, 201) and `PATCH /api/admin/categories/:id` (partial update, 200), both admin-only.

- [ ] **Step 1: Add the schema field**

In `backend/prisma/schema.prisma`, change the `Category` model from:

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

to:

```prisma
model Category {
  id        String   @id @default(uuid())
  name      String   @unique
  group     String
  icon      String
  sortOrder Int      @default(0)
  active    Boolean  @default(true)
  createdAt DateTime @default(now())

  workerProfiles WorkerProfile[]

  @@map("categories")
}
```

Run: `cd backend && npx prisma migrate dev --name add_category_active`
Expected: creates a new migration in `prisma/migrations/`, applies it, regenerates the Prisma client.

If `npx prisma migrate dev` fails because no TTY is available in your shell, use this documented fallback: run `npx prisma migrate dev --name add_category_active --create-only` (generates the migration file without a TTY prompt), inspect the generated SQL to confirm it's `ALTER TABLE "categories" ADD COLUMN "active" BOOLEAN NOT NULL DEFAULT true;`, then `npx prisma migrate deploy`, then `npx prisma generate`. Verify with `npx prisma migrate status` and by checking `node_modules/.prisma/client/index.d.ts` for an `active` field on the `Category` type — an EPERM warning on `prisma generate`'s native query-engine binary rename does NOT mean it failed; the TypeScript types regenerate independently of that binary.

- [ ] **Step 2: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts` (reuse the file's existing `adminEmail`, `createAdminAndToken`):

```ts
describe('POST /api/admin/categories', () => {
  const testCategoryName = 'Admin Test Category';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('creates a new category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪', sortOrder: 99 });

    expect(response.status).toBe(201);
    expect(response.body.name).toBe(testCategoryName);
    expect(response.body.active).toBe(true);
  });

  it('rejects a duplicate category name', async () => {
    const adminToken = await createAdminAndToken();
    await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(409);
  });

  it('rejects invalid input', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ group: 'Test Group' });

    expect(response.status).toBe(400);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app)
      .post('/api/admin/categories')
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(401);
  });
});

describe('PATCH /api/admin/categories/:id', () => {
  const testCategoryName = 'Admin Update Test Category';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: { in: [testCategoryName, 'Renamed Test Category'] } } });
  });

  it("updates a category's fields", async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .patch(`/api/admin/categories/${created.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: 'Renamed Test Category', icon: '🔬' });

    expect(response.status).toBe(200);
    expect(response.body.name).toBe('Renamed Test Category');
    expect(response.body.icon).toBe('🔬');
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "categories" --verbose`
Expected: FAIL with 404 (routes don't exist yet)

- [ ] **Step 4: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
const createCategorySchema = z.object({
  name: z.string().min(2),
  group: z.string().min(2),
  icon: z.string().min(1),
  sortOrder: z.number().int().optional(),
});

export async function createCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const parseResult = createCategorySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  let category;
  try {
    category = await prisma.category.create({ data: parseResult.data });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'A category with this name already exists' });
      return;
    }
    throw error;
  }

  res.status(201).json(category);
}

const updateCategorySchema = z.object({
  name: z.string().min(2).optional(),
  group: z.string().min(2).optional(),
  icon: z.string().min(1).optional(),
  sortOrder: z.number().int().optional(),
});

export async function updateCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const parseResult = updateCategorySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  let category;
  try {
    category = await prisma.category.update({ where: { id }, data: parseResult.data });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'A category with this name already exists' });
      return;
    }
    throw error;
  }

  res.status(200).json(category);
}
```

Add this import at the top of the file (`z` from `zod`, alongside the existing `Prisma`/`prisma`/`AuthenticatedRequest` imports):

```ts
import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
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
  listWorkers,
  listClients,
  createCategory,
  updateCategory,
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
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 6: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoints to create and update categories"
```

---

### Task 2: Admin hide/show + list-with-stats endpoints

**Files:**
- Modify: `backend/src/controllers/admin.controller.ts`
- Modify: `backend/src/routes/admin.routes.ts`
- Modify: `backend/tests/admin.test.ts`

**Interfaces:**
- Consumes: `Category.active` from Task 1.
- Produces: `POST /api/admin/categories/:id/hide`, `POST /api/admin/categories/:id/show` (each returning the updated category), and `GET /api/admin/categories` returning `{ categories: [{ id, name, group, icon, sortOrder, active, createdAt, workerCount, jobCount }] }`.

- [ ] **Step 1: Write the failing tests**

Add to the end of `backend/tests/admin.test.ts`:

```ts
describe('POST /api/admin/categories/:id/hide', () => {
  const testCategoryName = 'Admin Hide Test Category';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('hides a category', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.active).toBe(false);
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/hide')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/hide')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/categories/:id/show', () => {
  const testCategoryName = 'Admin Show Test Category';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('shows a previously hidden category', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });
    await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    const response = await request(app)
      .post(`/api/admin/categories/${created.body.id}/show`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.active).toBe(true);
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/show')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/show')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('GET /api/admin/categories', () => {
  const testCategoryName = 'Admin List Test Category';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('lists categories with worker and job counts', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const plumbing = response.body.categories.find((c: { name: string }) => c.name === 'Plumbing');
    expect(plumbing).toBeDefined();
    expect(typeof plumbing.workerCount).toBe('number');
    expect(typeof plumbing.jobCount).toBe('number');
  });

  it('includes hidden categories in the admin list', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });
    await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const hidden = response.body.categories.find((c: { name: string }) => c.name === testCategoryName);
    expect(hidden).toBeDefined();
    expect(hidden.active).toBe(false);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    });

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/categories');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/admin.test.ts -t "hide|show|GET /api/admin/categories" --verbose`
Expected: FAIL with 404 (routes don't exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/admin.controller.ts`, add at the end:

```ts
export async function hideCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  const category = await prisma.category.update({ where: { id }, data: { active: false } });

  res.status(200).json(category);
}

export async function showCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  const category = await prisma.category.update({ where: { id }, data: { active: true } });

  res.status(200).json(category);
}

export async function listCategoriesWithStats(req: AuthenticatedRequest, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({
    orderBy: [{ group: 'asc' }, { sortOrder: 'asc' }],
    include: { _count: { select: { workerProfiles: true } } },
  });

  const jobCounts = await Promise.all(
    categories.map((category) =>
      prisma.booking.count({
        where: { worker: { workerProfile: { is: { categoryId: category.id } } } },
      }),
    ),
  );

  const categoriesWithStats = categories.map((category, index) => {
    const { _count, ...rest } = category;
    return { ...rest, workerCount: _count.workerProfiles, jobCount: jobCounts[index] };
  });

  res.status(200).json({ categories: categoriesWithStats });
}
```

Note: the `workerProfile: { is: { categoryId: ... } }` wrapper is required, not an optional stylistic choice — `WorkerProfile` is an optional (`?`) relation on `User`, and this Prisma version's generated `WorkerProfileNullableRelationFilter` only exposes `is`/`isNot`, not a bare shorthand (this exact pattern was needed and confirmed in the immediately-prior Admin User Management plan's `listWorkers` endpoint — same codebase, same Prisma version, same fix).

In `backend/src/routes/admin.routes.ts`, update the import and add the three routes:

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
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/admin.test.ts --verbose`
Expected: PASS (all tests in the file)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/admin.controller.ts backend/src/routes/admin.routes.ts backend/tests/admin.test.ts
git commit -m "feat: add admin endpoints to hide/show and list categories with stats"
```

---

### Task 3: Gate public category browsing and worker-profile creation

**Files:**
- Modify: `backend/src/controllers/categories.controller.ts`
- Modify: `backend/src/controllers/workers.controller.ts`
- Modify: `backend/tests/categories.test.ts`
- Modify: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `Category.active` from Task 1.

- [ ] **Step 1: Write the failing tests**

First, add a top-level import to `backend/tests/categories.test.ts` (it currently has no `prisma` import at all — needed for the new test's setup/cleanup). Change:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
```

to:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
```

Then add to the end of `backend/tests/categories.test.ts`:

```ts
describe('GET /api/categories — hidden category exclusion', () => {
  const hiddenCategoryName = 'Public Hidden Test Category';

  afterEach(async () => {
    await prisma.category.deleteMany({ where: { name: hiddenCategoryName } });
  });

  it('excludes hidden categories from the public list', async () => {
    await prisma.category.create({
      data: { name: hiddenCategoryName, group: 'Test Group', icon: '🧪', active: false },
    });

    const response = await request(app).get('/api/categories');

    expect(response.status).toBe(200);
    const allCategoryNames = response.body.groups.flatMap(
      (g: { categories: Array<{ name: string }> }) => g.categories.map((c) => c.name),
    );
    expect(allCategoryNames).not.toContain(hiddenCategoryName);
  });
});
```

Add this test to the `describe('Worker profile endpoints', ...)` block in `backend/tests/workers.test.ts`:

```ts
  it('rejects creating a worker profile with a hidden categoryId', async () => {
    const hiddenCategoryName = 'Worker Hidden Test Category';

    try {
      const hiddenCategory = await prisma.category.create({
        data: { name: hiddenCategoryName, group: 'Test Group', icon: '🧪', active: false },
      });

      const response = await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send({ categoryId: hiddenCategory.id, trade: 'Master Plumber', visitFee: 75 });

      expect(response.status).toBe(400);
    } finally {
      await prisma.category.deleteMany({ where: { name: hiddenCategoryName } });
    }
  });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/categories.test.ts tests/workers.test.ts -t "hidden" --verbose`
Expected: FAIL — the public list still includes the hidden test category, and worker-profile creation succeeds (201) instead of being rejected (400), since neither endpoint checks `active` yet.

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/categories.controller.ts`, change `listCategories` from:

```ts
export async function listCategories(_req: Request, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({ orderBy: { sortOrder: 'asc' } });
```

to:

```ts
export async function listCategories(_req: Request, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({ where: { active: true }, orderBy: { sortOrder: 'asc' } });
```

In `backend/src/controllers/workers.controller.ts`, change `createWorkerProfile`'s category check from:

```ts
  const category = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
  if (!category) {
    res.status(400).json({ error: 'categoryId does not match an existing category' });
    return;
  }
```

to:

```ts
  const category = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an existing category' });
    return;
  }
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd backend && npx jest tests/categories.test.ts tests/workers.test.ts --verbose`
Expected: PASS (all tests in both files)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/categories.controller.ts backend/src/controllers/workers.controller.ts backend/tests/categories.test.ts backend/tests/workers.test.ts
git commit -m "feat: exclude hidden categories from public browsing and profile creation"
```

---

## Final Verification

After all 3 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (120 existing + roughly 23 new from this plan) to pass.
2. Confirm the seed script still works unmodified: `npx prisma db seed` (or `ts-node prisma/seed.ts`) should re-upsert all 12 categories without resetting any admin-hidden category's `active` flag (the `update` object in `seed.ts` never includes `active`).
3. Confirm no route under `/api/admin` skips `requireAuth`/`requireAdminAuth`: `grep -n "adminRouter\." backend/src/routes/admin.routes.ts` — every line should include both middlewares.
4. Confirm `bookings.controller.ts`, `reviews.controller.ts`, `favourites.controller.ts`, and `searchWorkers`/`getWorkerProfile` in `workers.controller.ts` are untouched by this plan (`git diff main...HEAD --name-only` should list only the migration, schema, admin controller/routes, categories controller, `createWorkerProfile` in workers controller, and the touched test files).
