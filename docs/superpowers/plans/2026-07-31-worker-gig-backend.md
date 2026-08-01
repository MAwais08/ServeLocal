# Worker Gig Backend API & Data Model Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the Node.js / Express / Prisma backend data model, controllers, routes, and Jest test suite for Worker Service Gigs (`Gig`).

**Architecture:** Add `Gig` Prisma model and `GigPriceType` enum, write Zod schemas and async controllers for `/api/gigs` (creation, public browse/search with subscription/verification gating, detail view with view count incrementing, my-gigs list, owner updates, deletion, photo upload via Cloudinary), mount router in `app.ts`, and cover with a complete Jest test suite hitting the real Neon database.

**Tech Stack:** TypeScript, Node.js, Express, Prisma (PostgreSQL), Zod, Multer + Cloudinary (`uploadBuffer`), Jest + Supertest.

## Global Constraints

- Backend path: `backend/`
- Every async route handler must be wrapped in `asyncHandler` middleware.
- `req.user` comes from `requireAuth` middleware (`AuthenticatedRequest`).
- Gating for gig creation/updates: caller must be `WORKER`, `verificationStatus === 'APPROVED'`, `subscriptionStatus` in `['ACTIVE', 'TRIALING']`, and `suspended === false`.
- Public browse (`GET /api/gigs`) filters for `active === true`, verified, subscribed, non-suspended worker, and active category.
- Unit/integration tests run with `npm test` or `npx jest tests/gigs.test.ts` from `backend/`.

---

### Task 1: Prisma Schema & Database Migration

**Files:**
- Modify: `backend/prisma/schema.prisma:10-45` (add `GigPriceType` enum), `backend/prisma/schema.prisma:102-134` (update `Worker` model), `backend/prisma/schema.prisma:160-173` (update `Category` model), `backend/prisma/schema.prisma:330` (add `Gig` model)

**Interfaces:**
- Produces: Prisma `Gig` model & `GigPriceType` enum available via `@prisma/client`.

- [ ] **Step 1: Update `schema.prisma`**

Add `GigPriceType` enum in `backend/prisma/schema.prisma`:
```prisma
enum GigPriceType {
  FIXED
  HOURLY
  STARTING_AT
}
```

Add `gigs Gig[]` relation to `Worker` model:
```prisma
model Worker {
  ...
  gigs Gig[]
  ...
}
```

Add `gigs Gig[]` relation to `Category` model:
```prisma
model Category {
  ...
  gigs Category[] -> gigs Gig[]
  ...
}
```

Add `Gig` model at the bottom of `backend/prisma/schema.prisma`:
```prisma
model Gig {
  id                       String       @id @default(uuid())
  workerId                 String
  worker                   Worker       @relation(fields: [workerId], references: [id], onDelete: Cascade)
  categoryId               String
  category                 Category     @relation(fields: [categoryId], references: [id])
  title                    String
  description              String
  price                    Decimal      @db.Decimal(10, 2)
  priceType                GigPriceType @default(FIXED)
  estimatedDurationMinutes Int?
  photoUrls                String[]
  active                   Boolean      @default(true)
  viewsCount               Int          @default(0)
  bookingsCount            Int          @default(0)
  createdAt                DateTime     @default(now())
  updatedAt                DateTime     @updatedAt

  @@index([workerId])
  @@index([categoryId, active])
  @@map("gigs")
}
```

- [ ] **Step 2: Apply Prisma Migration**

Run from `backend/`:
```bash
npx prisma migrate dev --name add_gig_model
```
Expected: Migration created and applied successfully, Prisma Client generated.

- [ ] **Step 3: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations
git commit -m "schema: add Gig model and GigPriceType enum"
```

---

### Task 2: Controller & Routes Implementation

**Files:**
- Create: `backend/src/controllers/gigs.controller.ts`
- Create: `backend/src/routes/gigs.routes.ts`
- Modify: `backend/src/app.ts`

**Interfaces:**
- Produces: Express routes under `/api/gigs` implementing `createGig`, `getMyGigs`, `listGigs`, `getGig`, `updateGig`, `deleteGig`, and `uploadGigPhoto`.

- [ ] **Step 1: Create `backend/src/controllers/gigs.controller.ts`**

Write `backend/src/controllers/gigs.controller.ts`:
```typescript
import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

const createGigSchema = z.object({
  categoryId: z.string().uuid(),
  title: z.string().min(3).max(100),
  description: z.string().min(10),
  price: z.number().positive(),
  priceType: z.enum(['FIXED', 'HOURLY', 'STARTING_AT']).default('FIXED'),
  estimatedDurationMinutes: z.number().int().positive().optional(),
  photoUrls: z.array(z.string().url()).optional(),
});

const updateGigSchema = z.object({
  categoryId: z.string().uuid().optional(),
  title: z.string().min(3).max(100).optional(),
  description: z.string().min(10).optional(),
  price: z.number().positive().optional(),
  priceType: z.enum(['FIXED', 'HOURLY', 'STARTING_AT']).optional(),
  estimatedDurationMinutes: z.number().int().positive().nullable().optional(),
  photoUrls: z.array(z.string().url()).optional(),
  active: z.boolean().optional(),
});

export async function createGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (
    !worker ||
    worker.verificationStatus !== 'APPROVED' ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus) ||
    worker.suspended
  ) {
    res.status(403).json({ error: 'Only verified, active, non-suspended workers can create gigs' });
    return;
  }

  const parseResult = createGigSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { categoryId, photoUrls, ...rest } = parseResult.data;

  const category = await prisma.category.findUnique({ where: { id: categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an active category' });
    return;
  }

  const gig = await prisma.gig.create({
    data: {
      workerId: userId,
      categoryId,
      photoUrls: photoUrls ?? [],
      ...rest,
    },
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(201).json(gig);
}

export async function getMyGigs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const gigs = await prisma.gig.findMany({
    where: { workerId: userId },
    orderBy: { createdAt: 'desc' },
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(200).json(gigs);
}

export async function listGigs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { categoryId, query, page = '1', limit = '20' } = req.query;

  const pageNum = Math.max(1, parseInt(page as string, 10) || 1);
  const limitNum = Math.min(50, Math.max(1, parseInt(limit as string, 10) || 20));
  const skip = (pageNum - 1) * limitNum;

  const whereClause: any = {
    active: true,
    category: { active: true },
    worker: {
      verificationStatus: 'APPROVED',
      subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
      suspended: false,
    },
  };

  if (categoryId && typeof categoryId === 'string') {
    whereClause.categoryId = categoryId;
  }

  if (query && typeof query === 'string' && query.trim().length > 0) {
    const q = query.trim();
    whereClause.OR = [
      { title: { contains: q, mode: 'insensitive' } },
      { description: { contains: q, mode: 'insensitive' } },
    ];
  }

  const [gigs, total] = await Promise.all([
    prisma.gig.findMany({
      where: whereClause,
      orderBy: { createdAt: 'desc' },
      skip,
      take: limitNum,
      include: {
        category: { select: { id: true, name: true, group: true, icon: true } },
        worker: {
          select: {
            id: true,
            fullName: true,
            avatarUrl: true,
            trade: true,
            visitFee: true,
            location: true,
          },
        },
      },
    }),
    prisma.gig.count({ where: whereClause }),
  ]);

  res.status(200).json({ gigs, total, page: pageNum, limit: limitNum });
}

export async function getGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const gig = await prisma.gig.findUnique({
    where: { id },
    include: {
      category: { select: { id: true, name: true, group: true, icon: true } },
      worker: {
        select: {
          id: true,
          fullName: true,
          avatarUrl: true,
          trade: true,
          visitFee: true,
          location: true,
        },
      },
    },
  });

  if (!gig) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  // Increment views count atomically
  await prisma.gig.update({
    where: { id },
    data: { viewsCount: { increment: 1 } },
  });

  res.status(200).json(gig);
}

export async function updateGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const existing = await prisma.gig.findUnique({ where: { id } });

  if (!existing) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  if (existing.workerId !== userId) {
    res.status(403).json({ error: 'Only the creator of this gig can update it' });
    return;
  }

  const parseResult = updateGigSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  if (parseResult.data.categoryId) {
    const cat = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
    if (!cat || !cat.active) {
      res.status(400).json({ error: 'categoryId does not match an active category' });
      return;
    }
  }

  const updated = await prisma.gig.update({
    where: { id },
    data: parseResult.data,
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(200).json(updated);
}

export async function deleteGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const existing = await prisma.gig.findUnique({ where: { id } });

  if (!existing) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  if (existing.workerId !== userId) {
    res.status(403).json({ error: 'Only the creator of this gig can delete it' });
    return;
  }

  await prisma.gig.delete({ where: { id } });
  res.status(200).json({ message: 'Gig deleted successfully' });
}

export async function uploadGigPhoto(req: AuthenticatedRequest, res: Response): Promise<void> {
  if (!req.file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const photoUrl = await uploadBuffer(req.file.buffer);
  res.status(200).json({ photoUrl });
}
```

- [ ] **Step 2: Create `backend/src/routes/gigs.routes.ts`**

Write `backend/src/routes/gigs.routes.ts`:
```typescript
import { Router, Request, Response, NextFunction } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  createGig,
  getMyGigs,
  listGigs,
  getGig,
  updateGig,
  deleteGig,
  uploadGigPhoto,
} from '../controllers/gigs.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

const gigPhotoUploadMiddleware = (req: Request, res: Response, next: NextFunction) => {
  upload.fields([
    { name: 'file', maxCount: 1 },
    { name: 'photo', maxCount: 1 },
    { name: 'image', maxCount: 1 },
    { name: 'avatar', maxCount: 1 },
  ])(req, res, (err) => {
    if (err) return next(err);
    const files = req.files as { [fieldname: string]: Express.Multer.File[] } | undefined;
    if (files) {
      for (const field of ['file', 'photo', 'image', 'avatar']) {
        if (files[field] && files[field].length > 0) {
          req.file = files[field][0];
          break;
        }
      }
    }
    next();
  });
};

export const gigsRouter = Router();

gigsRouter.get('/', asyncHandler(listGigs));
gigsRouter.get('/me', requireAuth, asyncHandler(getMyGigs));
gigsRouter.post('/', requireAuth, asyncHandler(createGig));
gigsRouter.post('/photos', requireAuth, gigPhotoUploadMiddleware, asyncHandler(uploadGigPhoto));
gigsRouter.get('/:id', asyncHandler(getGig));
gigsRouter.patch('/:id', requireAuth, asyncHandler(updateGig));
gigsRouter.delete('/:id', requireAuth, asyncHandler(deleteGig));
```

- [ ] **Step 3: Register `gigsRouter` in `backend/src/app.ts`**

In `backend/src/app.ts`:
Import `gigsRouter` from `./routes/gigs.routes`:
```typescript
import { gigsRouter } from './routes/gigs.routes';
```
And mount it alongside other routes:
```typescript
app.use('/api/gigs', gigsRouter);
```

- [ ] **Step 4: Verify Compilation**

Run from `backend/`:
```bash
npm run build
```
Expected: Clean compilation with 0 errors.

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/gigs.controller.ts backend/src/routes/gigs.routes.ts backend/src/app.ts
git commit -m "feat: add Gig controllers, routes, and app router integration"
```

---

### Task 3: Integration Test Suite (`backend/tests/gigs.test.ts`)

**Files:**
- Create: `backend/tests/gigs.test.ts`

**Interfaces:**
- Produces: Passing Jest test suite for all Gig endpoints against real Neon PostgreSQL database.

- [ ] **Step 1: Create `backend/tests/gigs.test.ts`**

Write complete test file `backend/tests/gigs.test.ts`:
```typescript
import request from 'supertest';
import { app } from '../src/app';
import { prisma } from '../src/lib/prisma';
import jwt from 'jsonwebtoken';

jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/test/image/upload/v1/gig.jpg'),
}));

const JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

function generateToken(userId: string, role: string) {
  return jwt.sign({ userId, role }, JWT_SECRET, { expiresIn: '1h' });
}

describe('Worker Gig API Endpoints (/api/gigs)', () => {
  let categoryId: string;
  let hiddenCategoryId: string;
  let verifiedWorkerId: string;
  let verifiedWorkerToken: string;
  let unverifiedWorkerId: string;
  let unverifiedWorkerToken: string;
  let clientToken: string;

  beforeAll(async () => {
    // Create test categories
    const cat = await prisma.category.create({
      data: { name: 'Gig Test Category ' + Date.now(), group: 'Services', icon: 'wrench', active: true },
    });
    categoryId = cat.id;

    const hiddenCat = await prisma.category.create({
      data: { name: 'Gig Test Hidden Category ' + Date.now(), group: 'Services', icon: 'wrench', active: false },
    });
    hiddenCategoryId = hiddenCat.id;

    // Create verified active worker
    const worker = await prisma.worker.create({
      data: {
        email: `gigworker_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Gig Worker',
        categoryId,
        trade: 'Plumber',
        visitFee: 50.0,
        verificationStatus: 'APPROVED',
        subscriptionStatus: 'ACTIVE',
      },
    });
    verifiedWorkerId = worker.id;
    verifiedWorkerToken = generateToken(worker.id, 'WORKER');

    // Create unverified worker
    const unverifiedWorker = await prisma.worker.create({
      data: {
        email: `unverified_gig_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Unverified Worker',
        categoryId,
        trade: 'Painter',
        visitFee: 40.0,
        verificationStatus: 'PENDING',
        subscriptionStatus: 'INACTIVE',
      },
    });
    unverifiedWorkerId = unverifiedWorker.id;
    unverifiedWorkerToken = generateToken(unverifiedWorker.id, 'WORKER');

    // Create client
    const client = await prisma.client.create({
      data: {
        email: `gigclient_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Gig Client',
      },
    });
    clientToken = generateToken(client.id, 'CLIENT');
  });

  afterAll(async () => {
    await prisma.gig.deleteMany({ where: { categoryId } });
    await prisma.worker.deleteMany({ where: { id: { in: [verifiedWorkerId, unverifiedWorkerId] } } });
    await prisma.category.deleteMany({ where: { id: { in: [categoryId, hiddenCategoryId] } } });
  });

  describe('POST /api/gigs (Create Gig)', () => {
    it('allows a verified, active worker to create a gig', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          categoryId,
          title: 'Pipe Leak Repair',
          description: 'Emergency leak repair for kitchen and bathroom pipes.',
          price: 120.0,
          priceType: 'FIXED',
          estimatedDurationMinutes: 60,
        });

      expect(res.status).toBe(201);
      expect(res.body).toHaveProperty('id');
      expect(res.body.title).toBe('Pipe Leak Repair');
      expect(res.body.workerId).toBe(verifiedWorkerId);
    });

    it('rejects unverified/unpaid worker with 403', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${unverifiedWorkerToken}`)
        .send({
          categoryId,
          title: 'Unverified Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(403);
    });

    it('rejects client role with 403', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          categoryId,
          title: 'Client Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(403);
    });

    it('rejects invalid or hidden categoryId with 400', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          categoryId: hiddenCategoryId,
          title: 'Hidden Cat Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(400);
    });
  });

  describe('GET /api/gigs/me', () => {
    it('returns worker own gigs list', async () => {
      const res = await request(app)
        .get('/api/gigs/me')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`);

      expect(res.status).toBe(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThanOrEqual(1);
    });
  });

  describe('GET /api/gigs (Public List & Search)', () => {
    it('lists active gigs with worker summary', async () => {
      const res = await request(app).get('/api/gigs');

      expect(res.status).toBe(200);
      expect(res.body).toHaveProperty('gigs');
      expect(Array.isArray(res.body.gigs)).toBe(true);
    });

    it('filters by categoryId', async () => {
      const res = await request(app).get(`/api/gigs?categoryId=${categoryId}`);

      expect(res.status).toBe(200);
      expect(res.body.gigs.every((g: any) => g.categoryId === categoryId)).toBe(true);
    });

    it('filters by search query substring', async () => {
      const res = await request(app).get('/api/gigs?query=Leak');

      expect(res.status).toBe(200);
      expect(res.body.gigs.some((g: any) => g.title.includes('Leak'))).toBe(true);
    });
  });

  describe('GET /api/gigs/:id (Detail & View Count)', () => {
    it('returns gig detail and increments view count', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Drain Inspection',
          description: 'Full camera inspection of drain pipes.',
          price: 80.0,
          priceType: 'FIXED',
        },
      });

      const res = await request(app).get(`/api/gigs/${created.id}`);

      expect(res.status).toBe(200);
      expect(res.body.id).toBe(created.id);

      const updated = await prisma.gig.findUnique({ where: { id: created.id } });
      expect(updated?.viewsCount).toBe(1);
    });

    it('returns 404 for nonexistent gig', async () => {
      const res = await request(app).get('/api/gigs/00000000-0000-0000-0000-000000000000');
      expect(res.status).toBe(404);
    });
  });

  describe('PATCH /api/gigs/:id (Update Gig)', () => {
    it('allows owner to update gig fields and toggle active state', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Old Title Test',
          description: 'Old description text goes here.',
          price: 90.0,
        },
      });

      const res = await request(app)
        .patch(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          title: 'New Title Test',
          active: false,
        });

      expect(res.status).toBe(200);
      expect(res.body.title).toBe('New Title Test');
      expect(res.body.active).toBe(false);
    });

    it('prevents non-owner from updating gig', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Protected Gig',
          description: 'Protected description text goes here.',
          price: 90.0,
        },
      });

      const anotherWorkerToken = generateToken('another-id', 'WORKER');
      const res = await request(app)
        .patch(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${anotherWorkerToken}`)
        .send({ title: 'Hacked Title' });

      expect(res.status).toBe(403);
    });
  });

  describe('DELETE /api/gigs/:id', () => {
    it('allows owner to delete gig', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Gig To Delete',
          description: 'Gig description to delete goes here.',
          price: 50.0,
        },
      });

      const res = await request(app)
        .delete(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${verifiedWorkerToken}`);

      expect(res.status).toBe(200);
      expect(res.body.message).toContain('deleted');
    });
  });

  describe('POST /api/gigs/photos (Photo Upload)', () => {
    it('uploads a photo buffer and returns URL', async () => {
      const res = await request(app)
        .post('/api/gigs/photos')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .attach('file', Buffer.from('fake-image-bytes'), 'test.jpg');

      expect(res.status).toBe(200);
      expect(res.body).toHaveProperty('photoUrl');
      expect(res.body.photoUrl).toContain('cloudinary');
    });
  });
});
```

- [ ] **Step 2: Run Tests**

Run from `backend/`:
```bash
npx jest tests/gigs.test.ts
```
Expected: All tests PASS against real database.

- [ ] **Step 3: Commit**

```bash
git add backend/tests/gigs.test.ts
git commit -m "test: add integration test suite for Worker Gig endpoints"
```
