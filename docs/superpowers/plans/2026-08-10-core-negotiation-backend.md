# Core Booking/Negotiation Flow — Backend Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a unified `Quote` model that lets either a client or worker propose a price (for a gig or a job-marketplace job) in chat, have the other side accept/decline/counter, and turn an accepted quote into exactly one `Booking` — fixing the duplicate-`Booking` bug in `acceptOffer`/`confirmAppointment` and giving every `Booking` a traceable origin.

**Architecture:** New `Quote` model attached to a `Conversation`, optionally tagged with `gigId`/`jobPostId`. `POST /api/conversations/:id/quotes` sends/counters (auto-superseding any prior active quote). `POST /api/quotes/:id/accept`/`decline` is a pure status flip by the *recipient*. `POST /api/bookings` is extended to accept a `quoteId`, deriving price/worker/traceability from the quote and creating the `Booking` — the sole creation path, enforced at the DB level by a `@unique` constraint on `Booking.quoteId`. `POST /api/offers/:id/accept` stops creating a `Booking` directly; it now opens the conversation and drops in the worker's offer as the first `Quote`.

**Tech Stack:** Express + TypeScript, Prisma/PostgreSQL (Neon), Zod inline schemas, Jest + Supertest against the real test database (no mocks).

**Design doc:** `docs/superpowers/specs/2026-08-10-core-negotiation-flow-design.md` — read it for full rationale/non-goals before starting. One refinement made during planning that isn't in the spec: accepting a quote (`POST /api/quotes/:id/accept`) is now a separate step from booking (`POST /api/bookings` with `quoteId`), because `POST /api/bookings` is client-only (it creates the `Booking` with `clientId = req.user.userId`) — a worker accepting a client-sent quote can't call it. So: recipient calls accept (status flips `PENDING` → `ACCEPTED`, works for either role), then the **client** side of that conversation calls `POST /api/bookings` with `quoteId` to actually create the booking (works whether the client was the quote's sender or its recipient, since it only requires `status === 'ACCEPTED'`, not that the caller was the one who just accepted it).

## Global Constraints

- Every new endpoint uses the existing `requireAuth` + `asyncHandler(...)` route pattern and inline Zod validation (`safeParse`, `400` with `error.flatten().fieldErrors` on failure) — match `backend/src/controllers/jobOffers.controller.ts` and `chat.controller.ts` exactly, don't invent a new error-shape convention.
- Money fields are `Decimal @db.Decimal(10, 2)`, serialized to JSON as `.toString()` — match the existing `finalAmount` convention in `bookings.controller.ts`.
- Tests run with Jest + Supertest against the real Neon test database (`backend/.env`'s `DATABASE_URL`) — no mocking Prisma. Follow the fixture/cleanup style already used in `backend/tests/jobPosts.test.ts` and `backend/tests/bookings.test.ts` (signup via `POST /api/auth/signup`, `afterEach` cleanup scoped by test email domain).
- Migration command: `npx prisma migrate dev --name <name>` run from `backend/`.
- Run `cd backend && npx tsc --noEmit` after any controller change to catch type errors before running tests (faster feedback than a full Jest run).

---

## Task 1: Schema — `Quote` model, `Booking`/`Message`/`Gig`/`JobPost`/`Conversation` additions

**Files:**
- Modify: `backend/prisma/schema.prisma`

**Interfaces:**
- Produces: `Quote` model (fields: `id`, `conversationId`, `gigId?`, `jobPostId?`, `senderRole` (`QuoteSenderRole`: `CLIENT`|`WORKER`), `senderId`, `price` (`Decimal`), `proposedAt?` (`DateTime`), `message?`, `status` (`QuoteStatus`: `PENDING`|`ACCEPTED`|`DECLINED`|`SUPERSEDED`), `createdAt`, `updatedAt`). `Booking.gigId?`, `Booking.jobPostId?`, `Booking.quoteId?` (unique). `Message.quoteId?`. Every later task's Prisma calls depend on these exact field names.

- [ ] **Step 1: Add the two new enums**

In `backend/prisma/schema.prisma`, immediately after the `AppointmentRequestStatus` enum (currently lines 76-79) and before `enum GigPriceType`, insert:

```prisma
enum QuoteSenderRole {
  CLIENT
  WORKER
}

enum QuoteStatus {
  PENDING
  ACCEPTED
  DECLINED
  SUPERSEDED
}
```

- [ ] **Step 2: Add the `Quote` model**

Immediately after the `AppointmentRequest` model (currently ends at line 362, right before `model Gig`), insert:

```prisma
model Quote {
  id             String          @id @default(uuid())
  conversationId String
  conversation   Conversation    @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  gigId          String?
  gig            Gig?            @relation(fields: [gigId], references: [id])
  jobPostId      String?
  jobPost        JobPost?        @relation(fields: [jobPostId], references: [id])
  senderRole     QuoteSenderRole
  senderId       String
  price          Decimal         @db.Decimal(10, 2)
  proposedAt     DateTime?
  message        String?
  status         QuoteStatus     @default(PENDING)
  createdAt      DateTime        @default(now())
  updatedAt      DateTime        @updatedAt

  messages Message[]
  booking  Booking?

  @@index([conversationId])
  @@map("quotes")
}
```

- [ ] **Step 3: Add `quotes Quote[]` back-relations to `Conversation`, `JobPost`, `Gig`**

In `model Conversation` (currently lines 273-283), change:

```prisma
  messages Message[]

  @@unique([participantOneId, participantTwoId])
```

to:

```prisma
  messages Message[]
  quotes   Quote[]

  @@unique([participantOneId, participantTwoId])
```

In `model JobPost` (currently lines 303-327), change:

```prisma
  offers JobOffer[]

  @@index([clientId])
```

to:

```prisma
  offers JobOffer[]
  quotes Quote[]

  @@index([clientId])
```

In `model Gig` (currently lines 364-387), change:

```prisma
  @@index([workerId])
  @@index([categoryId, active])
  @@map("gigs")
```

to:

```prisma
  quotes Quote[]

  @@index([workerId])
  @@index([categoryId, active])
  @@map("gigs")
```

- [ ] **Step 4: Add `quoteId`/`gigId`/`jobPostId` to `Booking`, `quoteId` to `Message`**

In `model Booking` (currently lines 185-208), change:

```prisma
  workerId      String
  worker        Worker        @relation("WorkerBookings", fields: [workerId], references: [id])
  scheduledAt   DateTime
```

to:

```prisma
  workerId      String
  worker        Worker        @relation("WorkerBookings", fields: [workerId], references: [id])
  gigId         String?
  gig           Gig?          @relation(fields: [gigId], references: [id])
  jobPostId     String?
  jobPost       JobPost?      @relation(fields: [jobPostId], references: [id])
  quoteId       String?       @unique
  quote         Quote?        @relation(fields: [quoteId], references: [id])
  scheduledAt   DateTime
```

In `model Message` (currently lines 285-301), change:

```prisma
  appointmentRequestId String?
  appointmentRequest   AppointmentRequest? @relation(fields: [appointmentRequestId], references: [id])
  readAt               DateTime?
```

to:

```prisma
  appointmentRequestId String?
  appointmentRequest   AppointmentRequest? @relation(fields: [appointmentRequestId], references: [id])
  quoteId              String?
  quote                Quote?              @relation(fields: [quoteId], references: [id])
  readAt               DateTime?
```

- [ ] **Step 5: Run the migration**

Run: `cd backend && npx prisma migrate dev --name add_quote_negotiation`
Expected: Prisma prompts/creates a new migration under `backend/prisma/migrations/`, applies it to the dev database, and regenerates `@prisma/client`. No data loss warnings expected (every new column is nullable or a new table).

- [ ] **Step 6: Verify the client typechecks**

Run: `cd backend && npx tsc --noEmit`
Expected: no errors (nothing references the new fields yet, so this just confirms the schema itself compiles).

- [ ] **Step 7: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations
git commit -m "feat(db): add Quote model for gig/job price negotiation"
```

---

## Task 2: `POST /api/conversations/:id/quotes` — send/counter a quote

**Files:**
- Create: `backend/src/controllers/quotes.controller.ts`
- Modify: `backend/src/routes/chat.routes.ts`
- Modify: `backend/src/controllers/chat.controller.ts` (surface `quote` on message reads)
- Test: `backend/tests/quotes.test.ts`

**Interfaces:**
- Consumes: `Quote`/`QuoteStatus`/`QuoteSenderRole` from `@prisma/client` (Task 1). `AuthenticatedRequest` from `../middleware/auth`. `asyncHandler` from `../middleware/asyncHandler`.
- Produces: `sendQuote(req, res)` exported from `quotes.controller.ts` — later tasks (3, 4, 5) add `acceptQuote`/`declineQuote` to this same file and rely on it existing. Route `POST /api/conversations/:id/quotes`.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/quotes.test.ts`:

```typescript
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'quote-client@example.com';
const workerEmail = 'quote-worker@example.com';
const otherEmail = 'quote-other@example.com';
const ALL_TEST_EMAILS = [clientEmail, workerEmail, otherEmail];

const PHONES: Record<string, string> = {
  [clientEmail]: '+15555559201',
  [workerEmail]: '+15555559202',
  [otherEmail]: '+15555559203',
};

async function getCategoryId(name: string): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name } });
  return category.id;
}

async function createClientAndToken(email: string, fullName: string): Promise<{ token: string; userId: string }> {
  const res = await request(app)
    .post('/api/auth/signup')
    .send({ email, password: 'supersecret123', fullName, phone: PHONES[email] });
  return { token: res.body.token, userId: res.body.user.id };
}

async function createWorkerAndToken(email: string, fullName: string, categoryId: string): Promise<{ token: string; userId: string }> {
  const res = await request(app)
    .post('/api/auth/signup')
    .send({ email, password: 'supersecret123', fullName, phone: PHONES[email], role: 'WORKER' });
  const token = res.body.token;
  const userId = res.body.user.id;
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
  return { token, userId };
}

async function conversationFixture(): Promise<{
  clientToken: string;
  clientId: string;
  workerToken: string;
  workerId: string;
  conversationId: string;
}> {
  const categoryId = await getCategoryId('Plumbing');
  const client = await createClientAndToken(clientEmail, 'Quote Client');
  const worker = await createWorkerAndToken(workerEmail, 'Quote Worker', categoryId);
  const startRes = await request(app)
    .post('/api/conversations/start')
    .set('Authorization', `Bearer ${client.token}`)
    .send({ otherUserId: worker.userId });

  return {
    clientToken: client.token,
    clientId: client.userId,
    workerToken: worker.token,
    workerId: worker.userId,
    conversationId: startRes.body.id,
  };
}

async function cleanupQuoteFixtures(): Promise<void> {
  await prisma.booking.deleteMany({
    where: { OR: [{ client: { email: { in: ALL_TEST_EMAILS } } }, { worker: { email: { in: ALL_TEST_EMAILS } } }] },
  });
  await prisma.message.deleteMany({});
  await prisma.quote.deleteMany({});
  await prisma.conversation.deleteMany({});
  await prisma.client.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
  await prisma.worker.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
}

describe('POST /api/conversations/:id/quotes', () => {
  afterEach(cleanupQuoteFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a quote and a quote-card message', async () => {
    const { workerToken, workerId, conversationId } = await conversationFixture();

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80, message: 'I can do it for $80' });

    expect(response.status).toBe(201);
    expect(response.body.price).toBe('80');
    expect(response.body.senderRole).toBe('WORKER');
    expect(response.body.senderId).toBe(workerId);
    expect(response.body.status).toBe('PENDING');

    const messages = await prisma.message.findMany({ where: { conversationId } });
    expect(messages).toHaveLength(1);
    expect(messages[0].quoteId).toBe(response.body.id);
  });

  it('supersedes a prior pending quote when a counter is sent', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();

    const first = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });

    const second = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ price: 60 });

    expect(second.status).toBe(201);

    const superseded = await prisma.quote.findUniqueOrThrow({ where: { id: first.body.id } });
    expect(superseded.status).toBe('SUPERSEDED');
  });

  it('rejects a sender who is not a participant in the conversation', async () => {
    const { conversationId } = await conversationFixture();
    const outsider = await createClientAndToken(otherEmail, 'Outsider');

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${outsider.token}`)
      .send({ price: 80 });

    expect(response.status).toBe(403);
  });

  it('rejects invalid input', async () => {
    const { workerToken, conversationId } = await conversationFixture();

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: -5 });

    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/quotes.test.ts -v`
Expected: FAIL — `Cannot find module '../src/controllers/quotes.controller'` or a `404` from the route not existing yet.

- [ ] **Step 3: Write `quotes.controller.ts`**

Create `backend/src/controllers/quotes.controller.ts`:

```typescript
import { Response } from 'express';
import { z } from 'zod';
import { QuoteStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const sendQuoteSchema = z.object({
  price: z.number().positive().max(99999999.99),
  proposedAt: z.string().datetime().optional(),
  message: z.string().max(1000).optional(),
  gigId: z.string().uuid().optional(),
  jobPostId: z.string().uuid().optional(),
});

async function resolveSenderRole(userId: string): Promise<'CLIENT' | 'WORKER' | null> {
  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) return 'CLIENT';
  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (worker) return 'WORKER';
  return null;
}

export async function sendQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = sendQuoteSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: conversationId } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id: conversationId } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const senderRole = await resolveSenderRole(userId);
  if (!senderRole) {
    res.status(404).json({ error: 'Sender account not found' });
    return;
  }

  const { price, proposedAt, message, gigId, jobPostId } = parseResult.data;

  if (gigId) {
    const gig = await prisma.gig.findUnique({ where: { id: gigId } });
    if (!gig) {
      res.status(404).json({ error: 'Gig not found' });
      return;
    }
  }

  if (jobPostId) {
    const jobPost = await prisma.jobPost.findUnique({ where: { id: jobPostId } });
    if (!jobPost) {
      res.status(404).json({ error: 'Job post not found' });
      return;
    }
  }

  const quote = await prisma.$transaction(async (tx) => {
    await tx.quote.updateMany({
      where: { conversationId, status: { in: [QuoteStatus.PENDING, QuoteStatus.ACCEPTED] } },
      data: { status: QuoteStatus.SUPERSEDED },
    });

    const created = await tx.quote.create({
      data: {
        conversationId,
        gigId,
        jobPostId,
        senderRole,
        senderId: userId,
        price,
        proposedAt: proposedAt ? new Date(proposedAt) : undefined,
        message,
      },
    });

    await tx.message.create({
      data: { conversationId, senderId: userId, quoteId: created.id },
    });

    return created;
  });

  res.status(201).json({ ...quote, price: quote.price.toString() });
}
```

- [ ] **Step 4: Wire the route**

In `backend/src/routes/chat.routes.ts`, change the import block:

```typescript
import {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
  sendImageMessage,
} from '../controllers/chat.controller';
```

to:

```typescript
import {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
  sendImageMessage,
} from '../controllers/chat.controller';
import { sendQuote } from '../controllers/quotes.controller';
```

and add, after the existing `chatRouter.post('/:id/read', ...)` line:

```typescript
chatRouter.post('/:id/quotes', requireAuth, asyncHandler(sendQuote));
```

- [ ] **Step 5: Surface `quote` on message reads**

In `backend/src/controllers/chat.controller.ts`, `listConversations` (around line 70) currently does:

```typescript
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true, appointmentRequest: true } },
```

Change to:

```typescript
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true, appointmentRequest: true, quote: true } },
```

And the `lastMessage` object literal (around lines 83-91) currently:

```typescript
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

Change to:

```typescript
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              appointmentRequest: lastMessage.appointmentRequest,
              quote: lastMessage.quote ? { ...lastMessage.quote, price: lastMessage.quote.price.toString() } : null,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

And `listMessages` (around line 133) currently:

```typescript
    include: { jobOffer: true, appointmentRequest: true },
```

Change to:

```typescript
    include: { jobOffer: true, appointmentRequest: true, quote: true },
```

- [ ] **Step 6: Run test to verify it passes**

Run: `cd backend && npx jest tests/quotes.test.ts -v`
Expected: PASS (all 4 tests).

- [ ] **Step 7: Commit**

```bash
git add backend/src/controllers/quotes.controller.ts backend/src/controllers/chat.controller.ts backend/src/routes/chat.routes.ts backend/tests/quotes.test.ts
git commit -m "feat: add POST /api/conversations/:id/quotes to send/counter a price quote"
```

---

## Task 3: `POST /api/quotes/:id/accept` and `POST /api/quotes/:id/decline`

**Files:**
- Modify: `backend/src/controllers/quotes.controller.ts`
- Create: `backend/src/routes/quotes.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/quotes.test.ts` (add to existing file)

**Interfaces:**
- Consumes: `sendQuote` pattern and `resolveSenderRole`-adjacent access-check style from Task 2's `quotes.controller.ts`.
- Produces: `acceptQuote(req, res)`, `declineQuote(req, res)` exported from `quotes.controller.ts`. Routes `POST /api/quotes/:id/accept`, `POST /api/quotes/:id/decline`. Task 4's `POST /api/bookings` extension relies on `QuoteStatus.ACCEPTED` being reachable via this endpoint.

- [ ] **Step 1: Write the failing tests**

Append to `backend/tests/quotes.test.ts` (after the existing `describe('POST /api/conversations/:id/quotes', ...)` block):

```typescript
describe('POST /api/quotes/:id/accept', () => {
  afterEach(cleanupQuoteFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lets the recipient accept a pending quote', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();
    const quoteRes = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });

    const response = await request(app)
      .post(`/api/quotes/${quoteRes.body.id}/accept`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('ACCEPTED');
  });

  it('rejects the sender accepting their own quote', async () => {
    const { workerToken, conversationId } = await conversationFixture();
    const quoteRes = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });

    const response = await request(app)
      .post(`/api/quotes/${quoteRes.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(400);
  });

  it('rejects accepting a non-pending quote', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();
    const quoteRes = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });
    await request(app).post(`/api/quotes/${quoteRes.body.id}/accept`).set('Authorization', `Bearer ${clientToken}`);

    const response = await request(app)
      .post(`/api/quotes/${quoteRes.body.id}/accept`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(409);
  });
});

describe('POST /api/quotes/:id/decline', () => {
  afterEach(cleanupQuoteFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lets the recipient decline a pending quote', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();
    const quoteRes = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });

    const response = await request(app)
      .post(`/api/quotes/${quoteRes.body.id}/decline`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('DECLINED');
  });

  it('allows a fresh quote after a decline', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();
    const firstQuote = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });
    await request(app).post(`/api/quotes/${firstQuote.body.id}/decline`).set('Authorization', `Bearer ${clientToken}`);

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ price: 60 });

    expect(response.status).toBe(201);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd backend && npx jest tests/quotes.test.ts -v`
Expected: FAIL — `POST /api/quotes/:id/accept` and `/decline` return 404 (route doesn't exist yet).

- [ ] **Step 3: Add `acceptQuote`/`declineQuote` to the controller**

Append to `backend/src/controllers/quotes.controller.ts`:

```typescript
export async function acceptQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const quote = await prisma.quote.findUnique({ where: { id }, include: { conversation: true } });

  if (!quote) {
    res.status(404).json({ error: 'Quote not found' });
    return;
  }

  const { conversation } = quote;
  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this quote' });
    return;
  }

  if (quote.senderId === userId) {
    res.status(400).json({ error: 'You cannot accept your own quote' });
    return;
  }

  if (quote.status !== QuoteStatus.PENDING) {
    res.status(409).json({ error: `Cannot accept a quote with status ${quote.status}` });
    return;
  }

  const updated = await prisma.quote.update({ where: { id }, data: { status: QuoteStatus.ACCEPTED } });

  res.status(200).json({ ...updated, price: updated.price.toString() });
}

export async function declineQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const quote = await prisma.quote.findUnique({ where: { id }, include: { conversation: true } });

  if (!quote) {
    res.status(404).json({ error: 'Quote not found' });
    return;
  }

  const { conversation } = quote;
  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this quote' });
    return;
  }

  if (quote.senderId === userId) {
    res.status(400).json({ error: 'You cannot decline your own quote' });
    return;
  }

  if (quote.status !== QuoteStatus.PENDING) {
    res.status(409).json({ error: `Cannot decline a quote with status ${quote.status}` });
    return;
  }

  const updated = await prisma.quote.update({ where: { id }, data: { status: QuoteStatus.DECLINED } });

  res.status(200).json({ ...updated, price: updated.price.toString() });
}
```

- [ ] **Step 4: Create the routes file and mount it**

Create `backend/src/routes/quotes.routes.ts`:

```typescript
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { acceptQuote, declineQuote } from '../controllers/quotes.controller';

export const quotesRouter = Router();

quotesRouter.post('/:id/accept', requireAuth, asyncHandler(acceptQuote));
quotesRouter.post('/:id/decline', requireAuth, asyncHandler(declineQuote));
```

In `backend/src/app.ts`, add the import alongside the other route imports (near `import { appointmentsRouter } from './routes/appointments.routes';`):

```typescript
import { quotesRouter } from './routes/quotes.routes';
```

and mount it alongside the other `app.use('/api/...')` lines (near `app.use('/api/appointments', appointmentsRouter);`):

```typescript
app.use('/api/quotes', quotesRouter);
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `cd backend && npx jest tests/quotes.test.ts -v`
Expected: PASS (all 8 tests across both describe blocks).

- [ ] **Step 6: Commit**

```bash
git add backend/src/controllers/quotes.controller.ts backend/src/routes/quotes.routes.ts backend/src/app.ts backend/tests/quotes.test.ts
git commit -m "feat: add quote accept/decline endpoints"
```

---

## Task 4: Extend `POST /api/bookings` to create a `Booking` from an accepted quote

**Files:**
- Modify: `backend/src/controllers/bookings.controller.ts`
- Test: `backend/tests/bookings.test.ts`

**Interfaces:**
- Consumes: `QuoteStatus` from `@prisma/client`. Reuses the `Quote`/`Conversation` shape from Tasks 1-3 (a quote's conversation has `participantOneId`/`participantTwoId`; the non-client participant is the worker).
- Produces: `POST /api/bookings` now accepts an optional `quoteId` (and optional `gigId` for the non-quote path). This is the task Task 5 relies on being live before job-marketplace mobile screens can be re-pointed (mobile plan, out of scope here).

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/bookings.test.ts` a new top-level `describe` block (after the existing `describe('POST /api/bookings', ...)` block, before any trailing code):

```typescript
describe('POST /api/bookings (from a quote)', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({
      where: { OR: [{ client: { email: { contains: 'booking' } } }, { worker: { email: { contains: 'booking' } } }] },
    });
    await prisma.message.deleteMany({});
    await prisma.quote.deleteMany({});
    await prisma.conversation.deleteMany({});
    await prisma.worker.deleteMany({ where: { email: { contains: 'booking' } } });
    await prisma.client.deleteMany({ where: { email: { contains: 'booking' } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function acceptedQuoteFixture(): Promise<{ clientToken: string; workerId: string; quoteId: string }> {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ otherUserId: workerId });
    const workerToken = signToken({ userId: workerId, role: 'WORKER' });
    const quoteRes = await request(app)
      .post(`/api/conversations/${startRes.body.id}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 65 });
    await request(app).post(`/api/quotes/${quoteRes.body.id}/accept`).set('Authorization', `Bearer ${clientToken}`);

    return { clientToken, workerId, quoteId: quoteRes.body.id };
  }

  it('creates a booking from an accepted quote, using its price', async () => {
    const { clientToken, workerId, quoteId } = await acceptedQuoteFixture();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        quoteId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(201);
    expect(response.body.workerId).toBe(workerId);
    expect(response.body.finalAmount).toBe('65');
    expect(response.body.quoteId).toBe(quoteId);
  });

  it('rejects booking from a quote that is not accepted', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ otherUserId: workerId });
    const workerToken = signToken({ userId: workerId, role: 'WORKER' });
    const quoteRes = await request(app)
      .post(`/api/conversations/${startRes.body.id}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 65 });

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        quoteId: quoteRes.body.id,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(409);
  });

  it('rejects booking the same quote twice', async () => {
    const { clientToken, quoteId } = await acceptedQuoteFixture();
    const payload = {
      quoteId,
      scheduledAt: '2026-08-01T09:00:00.000Z',
      address: '142 Market St, San Francisco',
      description: 'Kitchen sink is leaking',
    };
    await request(app).post('/api/bookings').set('Authorization', `Bearer ${clientToken}`).send(payload);

    const response = await request(app).post('/api/bookings').set('Authorization', `Bearer ${clientToken}`).send(payload);

    expect(response.status).toBe(409);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: FAIL — booking created without `quoteId` derivation, `finalAmount` won't be `'65'` (falls back to `worker.visitFee`), and `response.body.quoteId` is `undefined`.

- [ ] **Step 3: Extend `createBooking`**

In `backend/src/controllers/bookings.controller.ts`, change the import line:

```typescript
import { BookingStatus } from '@prisma/client';
```

to:

```typescript
import { BookingStatus, Prisma } from '@prisma/client';
```

Change `createBookingSchema` (currently lines 7-14) from:

```typescript
const createBookingSchema = z.object({
  workerId: z.string(),
  scheduledAt: z.string(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().url().optional(),
  finalAmount: z.union([z.number(), z.string()]).optional(),
});
```

to:

```typescript
const createBookingSchema = z.object({
  workerId: z.string().optional(),
  scheduledAt: z.string(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().url().optional(),
  finalAmount: z.union([z.number(), z.string()]).optional(),
  quoteId: z.string().uuid().optional(),
  gigId: z.string().uuid().optional(),
});
```

Replace the entire `createBooking` function body (currently lines 21-76) with:

```typescript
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

  const { scheduledAt, address, description, photoUrl, quoteId } = parseResult.data;

  if (quoteId) {
    const quote = await prisma.quote.findUnique({ where: { id: quoteId }, include: { conversation: true } });

    if (!quote) {
      res.status(404).json({ error: 'Quote not found' });
      return;
    }

    const { conversation } = quote;
    if (conversation.participantOneId !== clientId && conversation.participantTwoId !== clientId) {
      res.status(403).json({ error: 'You do not have access to this quote' });
      return;
    }

    if (quote.status !== 'ACCEPTED') {
      res.status(409).json({ error: `Cannot book from a quote with status ${quote.status}` });
      return;
    }

    const workerId = conversation.participantOneId === clientId ? conversation.participantTwoId : conversation.participantOneId;
    const worker = await prisma.worker.findUnique({ where: { id: workerId } });
    if (!worker) {
      res.status(400).json({ error: 'The other participant in this conversation is not a worker' });
      return;
    }

    try {
      const booking = await prisma.booking.create({
        data: {
          clientId,
          workerId: worker.id,
          gigId: quote.gigId,
          jobPostId: quote.jobPostId,
          quoteId: quote.id,
          scheduledAt: new Date(scheduledAt),
          address,
          description,
          photoUrl,
          finalAmount: quote.price,
          status: BookingStatus.PENDING,
        },
        include: { worker: true, client: true },
      });

      res.status(201).json({ ...booking, finalAmount: booking.finalAmount ? booking.finalAmount.toString() : null });
    } catch (error) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
        res.status(409).json({ error: 'This quote has already been booked' });
        return;
      }
      throw error;
    }
    return;
  }

  const { workerId, finalAmount, gigId } = parseResult.data;
  if (!workerId) {
    res.status(400).json({ error: { workerId: ['Required'] } });
    return;
  }

  const isUuid = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(workerId);
  let worker = await prisma.worker.findFirst({ where: { id: workerId } });
  if (!worker && !isUuid) {
    worker = await prisma.worker.findFirst({ where: { suspended: false } });
  }
  if (!worker) {
    res.status(404).json({ error: 'No worker profile found for this workerId' });
    return;
  }

  if (worker.id === clientId) {
    res.status(400).json({ error: 'You cannot book yourself' });
    return;
  }

  const amountVal = finalAmount !== undefined && finalAmount !== null ? parseFloat(finalAmount.toString()) : undefined;

  const booking = await prisma.booking.create({
    data: {
      clientId,
      workerId: worker.id,
      gigId,
      scheduledAt: new Date(scheduledAt),
      address,
      description,
      photoUrl,
      finalAmount: amountVal !== undefined && !isNaN(amountVal) ? amountVal : worker.visitFee,
      status: BookingStatus.PENDING,
    },
    include: {
      worker: true,
      client: true,
    },
  });

  const responseData = {
    ...booking,
    finalAmount: booking.finalAmount ? booking.finalAmount.toString() : null,
  };

  res.status(201).json(responseData);
}
```

Leave every other function in this file untouched.

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/bookings.test.ts -v`
Expected: PASS (all tests in the file, including the 3 new ones and the pre-existing plain-booking ones).

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/bookings.controller.ts backend/tests/bookings.test.ts
git commit -m "feat: create bookings from an accepted quote, with traceability to its gig/job"
```

---

## Task 5: Stop `acceptOffer` from creating a duplicate `Booking`

**Files:**
- Modify: `backend/src/controllers/jobOffers.controller.ts`
- Test: `backend/tests/jobPosts.test.ts`

**Interfaces:**
- Consumes: `Quote` creation pattern from Task 2's `sendQuote` (same shape: `conversationId`, `jobPostId`, `senderRole`, `senderId`, `price`, `message`).
- Produces: `acceptOffer` no longer creates a `Booking`. This is the last task in this plan — the job-marketplace mobile screens that call `POST /api/offers/:id/accept` are out of scope here (mobile plan, separate).

- [ ] **Step 1: Write the failing test**

In `backend/tests/jobPosts.test.ts`, find the test `'accepts an offer, declines the others, and fills the job post'` (currently lines 491-521, inside `describe('POST /api/offers/:id/accept', ...)`). Replace its body with:

```typescript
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

    const directBookings = await prisma.booking.findMany({ where: { workerId: workerA.userId } });
    expect(directBookings).toHaveLength(0);

    const quotes = await prisma.quote.findMany({ where: { jobPostId: jobPostRes.body.id } });
    expect(quotes).toHaveLength(1);
    expect(quotes[0].senderRole).toBe('WORKER');
    expect(quotes[0].senderId).toBe(workerA.userId);
    expect(quotes[0].price.toString()).toBe('95');
    expect(quotes[0].status).toBe('PENDING');

    const messages = await prisma.message.findMany({ where: { quoteId: quotes[0].id } });
    expect(messages).toHaveLength(1);
  }, 45000);
```

(Only the three new blocks after `expect(jobPost.status).toBe('FILLED');` are new; everything above it is unchanged.)

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/jobPosts.test.ts -t "accepts an offer, declines the others, and fills the job post" -v`
Expected: FAIL — `directBookings` has length 1 (the current code still creates a `Booking`), and `quotes` has length 0 (no `Quote` created yet).

- [ ] **Step 3: Modify `acceptOffer`**

In `backend/src/controllers/jobOffers.controller.ts`, change the import line:

```typescript
import { Prisma, BookingStatus } from '@prisma/client';
```

to:

```typescript
import { Prisma } from '@prisma/client';
```

(`BookingStatus` is no longer used in this file.)

Replace the `acceptOffer` function body (currently lines 92-138) with:

```typescript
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

  const [participantOneId, participantTwoId] = [userId, offer.workerId].sort();

  const updatedOffer = await prisma.$transaction(async (tx) => {
    const updated = await tx.jobOffer.update({ where: { id }, data: { status: 'ACCEPTED' } });

    await tx.jobOffer.updateMany({
      where: { jobPostId: offer.jobPostId, id: { not: id }, status: 'PENDING' },
      data: { status: 'DECLINED' },
    });

    await tx.jobPost.update({ where: { id: offer.jobPostId }, data: { status: 'FILLED' } });

    const conversation = await tx.conversation.upsert({
      where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
      create: { participantOneId, participantTwoId },
      update: {},
    });

    const quote = await tx.quote.create({
      data: {
        conversationId: conversation.id,
        jobPostId: offer.jobPostId,
        senderRole: 'WORKER',
        senderId: offer.workerId,
        price: offer.price,
        message: offer.message,
      },
    });

    await tx.message.create({
      data: { conversationId: conversation.id, senderId: offer.workerId, quoteId: quote.id },
    });

    return updated;
  });

  res.status(200).json(updatedOffer);
}
```

- [ ] **Step 4: Run the full job-posts suite to verify nothing else broke**

Run: `cd backend && npx jest tests/jobPosts.test.ts -v`
Expected: PASS — including the `POST /api/offers/:id/appointment` and `POST /api/appointments/:id/confirm` describe blocks, which don't assert anything about `Booking` non-existence and are unaffected by this change (verified during planning by reading their assertions directly).

- [ ] **Step 5: Run the full backend suite**

Run: `cd backend && npm test`
Expected: same pass/fail counts as the pre-existing baseline (197/255, per the 2026-08-10 audit — see `[[project-flow-professionalization-roadmap]]` memory) plus all new `quotes.test.ts` and extended `bookings.test.ts`/`jobPosts.test.ts` tests passing. No new failures.

- [ ] **Step 6: Commit**

```bash
git add backend/src/controllers/jobOffers.controller.ts backend/tests/jobPosts.test.ts
git commit -m "fix: stop acceptOffer from creating a duplicate Booking, create a Quote instead"
```

---

## Post-plan note

Mobile wiring (chat_screen.dart onto the real ChatService, the quote-card UI, the confirm-details step, job_offers_screen.dart's accept action) is a separate plan, written after this one is implemented and `npm test`/`flutter analyze` are both verified green — matching this repo's existing precedent of splitting one feature's backend and mobile halves into two plans (see `2026-07-31-worker-gig-backend.md` / `2026-07-31-mobile-gig-integration.md`).
