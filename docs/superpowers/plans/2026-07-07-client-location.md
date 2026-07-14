# Client Location Field Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a user set and read a free-text "location" string on their own profile, closing the gap where the design's "Create Account · Step 2" onboarding screen shows a location field ("San Francisco, CA · 94105") with no backing data or endpoint in this codebase.

**Architecture:** One new nullable `String` column on `User`, exposed on the existing `GET /api/users/me` and via a new `PATCH /api/users/me` endpoint — following the same free-text-string convention already used for `WorkerProfile.serviceArea` (no structured city/state/zip breakdown, no geocoding).

**Tech Stack:** TypeScript (`strict: true`), Express, Prisma + PostgreSQL (Neon), Zod, JWT auth (`requireAuth` middleware), Jest + Supertest (tests hit the real Neon database).

## Global Constraints

- `location` is a plain, free-text `String?` column — no structured city/state/zip fields, no geocoding/validation against a real-world address, matching the existing `WorkerProfile.serviceArea String?` precedent in this codebase.
- The new `PATCH /api/users/me` endpoint requires `requireAuth` (JWT) and only ever updates the caller's own row — there is no admin or public variant.
- Follow existing controller conventions exactly: `AuthenticatedRequest` from `../middleware/auth`, `req.user?.userId` checked first with a `401` guard, Zod `safeParse` with `res.status(400).json({ error: parseResult.error.flatten().fieldErrors })` on failure.
- `location` is optional at the User level (nullable, no default) — a user who never sets it keeps `location: null` forever; there is no requirement to backfill or force it during signup.
- After this plan's migration lands on `main`, `npx prisma generate` must be run in `backend/` before `npm test` will pass (a fast-forward merge does not regenerate the local Prisma client) — a known, recurring step for every schema-changing plan in this project.
- Tests hit the real Neon test database (no mocks). Follow the existing pattern exactly: signup via `POST /api/auth/signup` to get a token, unique fixed test emails, `afterEach` cleanup scoped to those emails, `afterAll` calls `prisma.$disconnect()`.

### Deliberately excluded from this plan

- No geocoding, no structured address fields, no map picker — the design shows a single display string, and this plan stores exactly that.
- No signup-flow change — `POST /api/auth/signup` is untouched. The design's onboarding "Step 2" screen (where location is shown alongside the "Add photo" avatar upload) already has a precedent for a separate, later call: avatar upload is its own endpoint (`POST /api/users/me/avatar`) called after signup, not part of the signup payload. Location follows the identical pattern via the new `PATCH /api/users/me`.
- No "Invite Worker" flow — deferred per user decision, tracked separately, not part of this plan.

## File Structure

- Modify: `backend/prisma/schema.prisma` — add `User.location String?`.
- Modify: `backend/src/controllers/users.controller.ts` — `getCurrentUser` includes `location`; add new `updateCurrentUser` function.
- Modify: `backend/src/routes/users.routes.ts` — add `PATCH /me` route.
- Create: `backend/tests/users.test.ts` additions (this file already exists — append to it).

---

### Task 1: Add `location` field, expose on GET, add PATCH endpoint

**Files:**
- Modify: `backend/prisma/schema.prisma:47` (insert after `fullName String` line)
- Modify: `backend/src/controllers/users.controller.ts`
- Modify: `backend/src/routes/users.routes.ts`
- Test: `backend/tests/users.test.ts`

**Interfaces:**
- Produces: `User.location String?` Prisma field. `updateCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void>` → `PATCH /api/users/me`, body `{ location: string }` (1-200 chars after trim), `200` with the same shape as `getCurrentUser`'s response (now including `location`).

- [ ] **Step 1: Add the `location` field to the schema**

Open `backend/prisma/schema.prisma`. In the `User` model, add `location String?` immediately after line 47 (`fullName String`):

```prisma
model User {
  id            String   @id @default(uuid())
  email         String   @unique
  passwordHash  String
  fullName      String
  location      String?
  phone         String?  @unique
```

- [ ] **Step 2: Run the migration**

Run (from `backend/`): `npx prisma migrate dev --name add_user_location`

Expected: migration applies cleanly, Prisma client regenerates. If you see an `EPERM`/rename warning on the query-engine binary, that is a known-harmless Windows quirk — confirm the client actually updated by checking that `node_modules/.prisma/client/index.d.ts` contains `location`.

- [ ] **Step 3: Write the failing tests**

Read the existing `backend/tests/users.test.ts` first to see its current fixtures and conventions, then append these tests at the end of the file (inside a new `describe` block — do not modify any existing test):

```ts
describe('PATCH /api/users/me', () => {
  const locationEmail = 'location-test@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: locationEmail } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function createUserAndToken(): Promise<string> {
    const res = await request(app).post('/api/auth/signup').send({
      email: locationEmail,
      password: 'supersecret123',
      fullName: 'Location Test User',
    });
    return res.body.token;
  }

  it('updates the location for the authenticated user', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: 'San Francisco, CA · 94105' });

    expect(response.status).toBe(200);
    expect(response.body.location).toBe('San Francisco, CA · 94105');
  });

  it('reflects the updated location on GET /api/users/me', async () => {
    const token = await createUserAndToken();

    await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: 'Austin, TX · 78701' });

    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.location).toBe('Austin, TX · 78701');
  });

  it('defaults to a null location for a freshly signed-up user', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.location).toBeNull();
  });

  it('rejects an empty location string', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: '   ' });

    expect(response.status).toBe(400);
  });

  it('rejects an unauthenticated request', async () => {
    const response = await request(app).patch('/api/users/me').send({ location: 'Somewhere' });

    expect(response.status).toBe(401);
  });
});
```

If `backend/tests/users.test.ts` does not already import `request`, `createApp`, `prisma`, and declare a local `app`, add these at the top of the file (check first — they likely already exist since this file already has other tests):

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `npx jest tests/users.test.ts`
Expected: FAIL — `PATCH /api/users/me` does not exist yet (`404`), and `GET /api/users/me`'s response has no `location` key (`undefined`, not `null`).

- [ ] **Step 5: Implement the controller and route**

Modify `backend/src/controllers/users.controller.ts`. Update `getCurrentUser`'s response object to include `location` (add the line after `phoneVerified: user.phoneVerified,`):

```ts
  res.status(200).json({
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone,
    phoneVerified: user.phoneVerified,
    location: user.location,
    role: user.role,
    avatarUrl: user.avatarUrl,
  });
```

Add this import at the top of the file, alongside the existing ones:

```ts
import { z } from 'zod';
```

Add this new function at the end of the file:

```ts
const updateCurrentUserSchema = z.object({
  location: z.string().trim().min(1).max(200),
});

export async function updateCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = updateCurrentUserSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const user = await prisma.user.update({
    where: { id: userId },
    data: { location: parseResult.data.location },
  });

  res.status(200).json({
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone,
    phoneVerified: user.phoneVerified,
    location: user.location,
    role: user.role,
    avatarUrl: user.avatarUrl,
  });
}
```

Modify `backend/src/routes/users.routes.ts`:

```ts
import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { getCurrentUser, uploadAvatar, updateCurrentUser } from '../controllers/users.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

export const usersRouter = Router();

usersRouter.get('/me', requireAuth, getCurrentUser);
usersRouter.patch('/me', requireAuth, updateCurrentUser);
usersRouter.post('/me/avatar', requireAuth, upload.single('file'), uploadAvatar);
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `npx jest tests/users.test.ts`
Expected: PASS (all tests in the file, including the pre-existing ones)

- [ ] **Step 7: Run the full suite**

Run: `npm test`
Expected: PASS (180 tests — 175 existing + 5 new)

- [ ] **Step 8: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/users.controller.ts backend/src/routes/users.routes.ts backend/tests/users.test.ts
git commit -m "feat: add user location field with GET/PATCH support"
```
