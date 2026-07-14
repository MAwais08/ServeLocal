# Worker Subscription (Stripe) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a worker start a $5/month Stripe subscription (with a 30-day free trial) to be listed on ServLocal, track its lifecycle via Stripe webhooks, and let the worker view their subscription status, billing history, and cancel.

**Architecture:** A new `subscriptions` slice (service + controller + routes) alongside the existing `workers`/`bookings` slices. `WorkerProfile` gains Stripe identifiers and a `subscriptionStatus` field updated exclusively by a Stripe webhook handler — never trust client-supplied subscription state. A new `Invoice` model gives an auditable local billing history, populated the same way (webhook-driven), so `GET /api/subscriptions/invoices` never has to call Stripe live. All outbound Stripe API calls are isolated in `src/services/stripe.service.ts`, mocked wholesale in tests (the same pattern already used for `cloudinary.service.ts` in `tests/avatar.test.ts`) — no test in this plan requires a real Stripe API key.

**Tech Stack:** Adds the official `stripe` npm SDK to the existing Express/TypeScript/Prisma/Zod/Jest stack. No new infrastructure beyond what `backend/` already has.

## Global Constraints

- No commission, ever, on client-to-worker job payments — this plan is the **one sanctioned exception**: Stripe here bills the worker's own $5/month platform subscription, never a client-to-worker job payment. Do not add any code path that charges a client or forwards money to a worker.
- US market: currency is always USD (the Stripe Price object created in the Dashboard — see Setup Prerequisites — must be USD; no currency field needed in our schema, matching `visitFee`/`finalAmount`).
- TypeScript `strict: true`.
- All HTTP routes live under `/api` (except `/health`). The Stripe webhook route is `/api/subscriptions/webhook` — still under `/api`, but registered before the global `express.json()` middleware since Stripe's signature verification needs the raw, unparsed body.
- Passwords are never included in API responses.
- Money fields use Prisma `Decimal`, never `Float` — `Invoice.amount` is `Decimal(10,2)`, matching `visitFee`/`finalAmount`.
- Every `prisma.<model>.create()` call protected by a `@@unique` constraint must be wrapped in try/catch checking `error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002'`, returning 409 (or, for a webhook handler where there's no HTTP client to return an error to, simply swallowing the duplicate and continuing) — this project's established TOCTOU-safe pattern, and Stripe explicitly documents that webhook events can be delivered more than once, so `Invoice.stripeInvoiceId` idempotency via this exact pattern is required, not optional.
- **Out of scope, by design:** this plan does NOT gate worker search/profile visibility by `subscriptionStatus`. `searchWorkers`/`getWorkerProfile` (from the Marketplace Core and Worker Operations plans) continue to show every `WorkerProfile` regardless of subscription state. Enforcing "only paying/trialing workers are listed" touches every existing worker-profile test fixture across three prior plans and deserves its own carefully-sequenced follow-up plan — do not add that filter here.

## Setup Prerequisites (manual, one-time, before Task 1)

1. Create a free Stripe account at https://dashboard.stripe.com/register if you don't have one. Stay in **test mode** (toggle in the top-right of the Dashboard) — no real charges happen in test mode.
2. In the Stripe Dashboard, go to **Product catalog → Add a product**. Name it "ServLocal Pro", set it to **Recurring**, **$5.00 USD**, billed **Monthly**. Save it, then copy the **Price ID** it generates (starts with `price_`) — this goes in `STRIPE_PRICE_ID`.
3. Go to **Developers → API keys** and copy the **Secret key** (starts with `sk_test_`) — this goes in `STRIPE_SECRET_KEY`.
4. For local webhook testing, install the [Stripe CLI](https://stripe.com/docs/stripe-cli) and run `stripe listen --forward-to localhost:4000/api/subscriptions/webhook`. It prints a webhook signing secret (starts with `whsec_`) — this goes in `STRIPE_WEBHOOK_SECRET`. (None of this plan's automated tests need this — they mock the Stripe SDK entirely. This is only needed for manually exercising the real flow.)
5. Add all four values (`STRIPE_SECRET_KEY`, `STRIPE_PRICE_ID`, `STRIPE_WEBHOOK_SECRET`, and the two URL vars from Task 1) to `backend/.env`. Like `TWILIO_*`/`CLOUDINARY_*`, these can stay empty for running the automated test suite — every test in this plan mocks `src/services/stripe.service.ts` wholesale.

---

### Task 1: Stripe SDK Setup + Start a Subscription (Checkout Session)

**Files:**
- Modify: `backend/package.json` (add `stripe` dependency)
- Modify: `backend/.env.example`
- Modify: `backend/src/config/env.ts`
- Modify: `backend/prisma/schema.prisma` (add `SubscriptionStatus` enum + 4 fields to `WorkerProfile`)
- Create: `backend/prisma/migrations/<timestamp>_add_worker_subscription_fields/` (generated by `prisma migrate dev`)
- Create: `backend/src/services/stripe.service.ts`
- Create: `backend/src/controllers/subscriptions.controller.ts`
- Create: `backend/src/routes/subscriptions.routes.ts`
- Modify: `backend/src/app.ts` (mount the new router)
- Create: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: existing `AuthenticatedRequest`/`requireAuth`, `prisma` singleton, `env` config object — all already in the codebase.
- Produces: `stripe.service.ts` exports `createCustomer(email, userId): Promise<string>` and `createCheckoutSession(customerId, userId): Promise<string>`, both consumed by Task 1's controller and mocked (via `jest.mock('../src/services/stripe.service', ...)`) by every later task's tests in this same file. `POST /api/subscriptions/checkout` returns `{ checkoutUrl: string }`. Later tasks (2-6) extend the same `subscriptions.controller.ts`, `subscriptions.routes.ts`, and `subscriptions.test.ts` files, and read/write the same `WorkerProfile.subscriptionStatus`/`stripeSubscriptionId`/`currentPeriodEnd` fields this task adds.

- [ ] **Step 1: Add the Stripe dependency**

In `backend/package.json`, add to `dependencies` (alphabetically, after `multer`):

```json
    "multer": "^2.2.0",
    "stripe": "^17.0.0",
    "twilio": "^5.2.3",
```

Run: `cd backend && npm install`
Expected: `stripe` appears in `node_modules/` and `package-lock.json` updates.

- [ ] **Step 2: Add Stripe env vars**

In `backend/.env.example`, add at the end:

```
STRIPE_SECRET_KEY=
STRIPE_WEBHOOK_SECRET=
STRIPE_PRICE_ID=
STRIPE_SUCCESS_URL=http://localhost:3000/subscription/success
STRIPE_CANCEL_URL=http://localhost:3000/subscription/cancel
```

In `backend/src/config/env.ts`, the file currently ends with:

```ts
  cloudinaryApiSecret: process.env.CLOUDINARY_API_SECRET ?? '',
};
```

Replace those two lines with:

```ts
  cloudinaryApiSecret: process.env.CLOUDINARY_API_SECRET ?? '',
  stripeSecretKey: process.env.STRIPE_SECRET_KEY ?? '',
  stripeWebhookSecret: process.env.STRIPE_WEBHOOK_SECRET ?? '',
  stripePriceId: process.env.STRIPE_PRICE_ID ?? '',
  stripeSuccessUrl: process.env.STRIPE_SUCCESS_URL ?? 'http://localhost:3000/subscription/success',
  stripeCancelUrl: process.env.STRIPE_CANCEL_URL ?? 'http://localhost:3000/subscription/cancel',
};
```

- [ ] **Step 3: Update the schema**

In `backend/prisma/schema.prisma`, add a new enum after `BookingStatus`:

```prisma
enum SubscriptionStatus {
  INACTIVE
  TRIALING
  ACTIVE
  PAST_DUE
  CANCELLED
}
```

Modify the `WorkerProfile` model to add four fields after `insuranceDocUrl`:

```prisma
model WorkerProfile {
  id                   String             @id @default(uuid())
  userId               String             @unique
  user                 User               @relation(fields: [userId], references: [id], onDelete: Cascade)
  categoryId           String
  category             Category           @relation(fields: [categoryId], references: [id])
  trade                String
  bio                  String?
  serviceArea          String?
  visitFee             Decimal            @db.Decimal(10, 2)
  verificationStatus   VerificationStatus @default(UNSUBMITTED)
  govIdUrl             String?
  insuranceDocUrl      String?
  stripeCustomerId     String?            @unique
  stripeSubscriptionId String?            @unique
  subscriptionStatus   SubscriptionStatus @default(INACTIVE)
  currentPeriodEnd     DateTime?
  createdAt            DateTime           @default(now())
  updatedAt            DateTime           @updatedAt

  @@map("worker_profiles")
}
```

- [ ] **Step 4: Run the migration**

Run: `cd backend && npx prisma migrate dev --name add_worker_subscription_fields`
Expected: Prisma creates a new folder under `prisma/migrations/`, applies it, and prints "Your database is now in sync with your schema."

- [ ] **Step 5: Write the failing test**

Create `backend/tests/subscriptions.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

jest.mock('../src/services/stripe.service', () => ({
  createCustomer: jest.fn().mockResolvedValue('cus_test123'),
  createCheckoutSession: jest.fn().mockResolvedValue('https://checkout.stripe.com/test-session'),
}));

import * as stripeService from '../src/services/stripe.service';

const app = createApp();
const email = 'subscription-worker@example.com';

async function getPlumbingCategoryId(): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  return category.id;
}

describe('POST /api/subscriptions/checkout', () => {
  let token: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    token = signupResponse.body.token;
    jest.clearAllMocks();
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a Stripe customer and returns a checkout URL for a worker with no existing customer', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post('/api/subscriptions/checkout')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.checkoutUrl).toBe('https://checkout.stripe.com/test-session');
    expect(stripeService.createCustomer).toHaveBeenCalledTimes(1);
  });

  it('reuses an existing Stripe customer on a second checkout attempt', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await request(app).post('/api/subscriptions/checkout').set('Authorization', `Bearer ${token}`);
    jest.clearAllMocks();

    const response = await request(app)
      .post('/api/subscriptions/checkout')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(stripeService.createCustomer).not.toHaveBeenCalled();
    expect(stripeService.createCheckoutSession).toHaveBeenCalledTimes(1);
  });

  it('rejects checkout for a user with no worker profile', async () => {
    const response = await request(app)
      .post('/api/subscriptions/checkout')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(404);
  });

  it('rejects unauthenticated requests', async () => {
    const response = await request(app).post('/api/subscriptions/checkout');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 6: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: FAIL — the test file imports `../src/services/stripe.service`, which doesn't exist yet, and hits `/api/subscriptions/checkout`, which returns 404 (no route registered).

- [ ] **Step 7: Write minimal implementation**

Create `backend/src/services/stripe.service.ts`:

```ts
import Stripe from 'stripe';
import { env } from '../config/env';

function getClient(): Stripe {
  return new Stripe(env.stripeSecretKey);
}

export async function createCustomer(email: string, userId: string): Promise<string> {
  const customer = await getClient().customers.create({ email, metadata: { userId } });
  return customer.id;
}

export async function createCheckoutSession(customerId: string, userId: string): Promise<string> {
  const session = await getClient().checkout.sessions.create({
    mode: 'subscription',
    customer: customerId,
    client_reference_id: userId,
    line_items: [{ price: env.stripePriceId, quantity: 1 }],
    subscription_data: { trial_period_days: 30 },
    success_url: env.stripeSuccessUrl,
    cancel_url: env.stripeCancelUrl,
  });

  if (!session.url) {
    throw new Error('Stripe did not return a checkout URL');
  }

  return session.url;
}
```

Create `backend/src/controllers/subscriptions.controller.ts`:

```ts
import { Response } from 'express';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import * as stripeService from '../services/stripe.service';

export async function startCheckout(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  let customerId = profile.stripeCustomerId;
  if (!customerId) {
    const user = await prisma.user.findUniqueOrThrow({ where: { id: userId } });
    customerId = await stripeService.createCustomer(user.email, userId);
    await prisma.workerProfile.update({ where: { userId }, data: { stripeCustomerId: customerId } });
  }

  const checkoutUrl = await stripeService.createCheckoutSession(customerId, userId);

  res.status(200).json({ checkoutUrl });
}
```

Create `backend/src/routes/subscriptions.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { startCheckout } from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, startCheckout);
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

export function createApp(): Express {
  const app = express();

  app.use(cors());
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

  return app;
}
```

- [ ] **Step 8: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (4/4)

- [ ] **Step 9: Commit**

```bash
git add backend/package.json backend/package-lock.json backend/.env.example backend/src/config/env.ts backend/prisma/schema.prisma backend/prisma/migrations backend/src/services/stripe.service.ts backend/src/controllers/subscriptions.controller.ts backend/src/routes/subscriptions.routes.ts backend/src/app.ts backend/tests/subscriptions.test.ts
git commit -m "feat: add Stripe checkout session for worker subscriptions"
```

---

### Task 2: Stripe Webhook — Subscription Lifecycle

**Files:**
- Modify: `backend/src/app.ts` (mount the raw-body webhook route BEFORE `express.json()`)
- Modify: `backend/src/services/stripe.service.ts` (add `constructWebhookEvent`)
- Modify: `backend/src/controllers/subscriptions.controller.ts` (add `handleWebhook`)
- Modify: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: `WorkerProfile.stripeSubscriptionId`/`subscriptionStatus`/`currentPeriodEnd` from Task 1.
- Produces: `POST /api/subscriptions/webhook` (public, no auth — Stripe calls it directly). `stripeService.constructWebhookEvent(rawBody: Buffer, signature: string): Stripe.Event`, mocked by every later webhook test in this file. Task 3 extends this same webhook handler's `switch` statement with two more event types.

**IMPORTANT — raw body requirement:** Stripe's webhook signature verification needs the exact bytes of the request body, not a JSON-parsed object. This route must be registered on `app` directly, with its own `express.raw()` middleware, BEFORE the global `app.use(express.json())` call — otherwise `req.body` would already be a parsed object by the time this route's handler runs, and signature verification would fail for every real request.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/subscriptions.test.ts` (update the `jest.mock` factory near the top of the file first, to add `constructWebhookEvent`):

```ts
jest.mock('../src/services/stripe.service', () => ({
  createCustomer: jest.fn().mockResolvedValue('cus_test123'),
  createCheckoutSession: jest.fn().mockResolvedValue('https://checkout.stripe.com/test-session'),
  constructWebhookEvent: jest.fn(),
}));
```

Then add this describe block at the end of the file:

```ts
describe('POST /api/subscriptions/webhook', () => {
  afterEach(async () => {
    await prisma.workerProfile.deleteMany({ where: { user: { email } } });
    await prisma.user.deleteMany({ where: { email } });
  });

  it('activates a trial on checkout.session.completed', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'checkout.session.completed',
      data: { object: { client_reference_id: workerUserId, subscription: 'sub_test123' } },
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const profile = await prisma.workerProfile.findUnique({ where: { userId: workerUserId } });
    expect(profile?.stripeSubscriptionId).toBe('sub_test123');
    expect(profile?.subscriptionStatus).toBe('TRIALING');
  });

  it('updates status on customer.subscription.updated', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_test456', subscriptionStatus: 'TRIALING' },
    });

    const periodEndSeconds = Math.floor(Date.now() / 1000) + 30 * 24 * 60 * 60;
    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'customer.subscription.updated',
      data: { object: { id: 'sub_test456', status: 'active', current_period_end: periodEndSeconds } },
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const profile = await prisma.workerProfile.findUnique({ where: { userId: workerUserId } });
    expect(profile?.subscriptionStatus).toBe('ACTIVE');
    expect(profile?.currentPeriodEnd).not.toBeNull();
  });

  it('marks the subscription cancelled on customer.subscription.deleted', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_test789', subscriptionStatus: 'ACTIVE' },
    });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'customer.subscription.deleted',
      data: { object: { id: 'sub_test789', status: 'canceled', current_period_end: Math.floor(Date.now() / 1000) } },
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const profile = await prisma.workerProfile.findUnique({ where: { userId: workerUserId } });
    expect(profile?.subscriptionStatus).toBe('CANCELLED');
  });

  it('rejects a webhook request with an invalid signature', async () => {
    (stripeService.constructWebhookEvent as jest.Mock).mockImplementation(() => {
      throw new Error('Invalid signature');
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'bad-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(400);
  });

  it('rejects a webhook request with no Stripe-Signature header', async () => {
    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts -t "POST /api/subscriptions/webhook" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/services/stripe.service.ts`, add at the end:

```ts
export function constructWebhookEvent(rawBody: Buffer, signature: string): Stripe.Event {
  return getClient().webhooks.constructEvent(rawBody, signature, env.stripeWebhookSecret);
}
```

In `backend/src/controllers/subscriptions.controller.ts`, update the imports and add the new function:

```ts
import { Request, Response } from 'express';
import Stripe from 'stripe';
import { SubscriptionStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import * as stripeService from '../services/stripe.service';

function mapStripeStatus(status: Stripe.Subscription.Status): SubscriptionStatus {
  switch (status) {
    case 'trialing':
      return 'TRIALING';
    case 'active':
      return 'ACTIVE';
    case 'past_due':
    case 'unpaid':
      return 'PAST_DUE';
    case 'canceled':
    case 'incomplete_expired':
      return 'CANCELLED';
    default:
      return 'INACTIVE';
  }
}

export async function handleWebhook(req: Request, res: Response): Promise<void> {
  const signature = req.headers['stripe-signature'];
  if (typeof signature !== 'string') {
    res.status(400).json({ error: 'Missing Stripe-Signature header' });
    return;
  }

  let event: Stripe.Event;
  try {
    event = stripeService.constructWebhookEvent(req.body, signature);
  } catch {
    res.status(400).json({ error: 'Invalid Stripe webhook signature' });
    return;
  }

  switch (event.type) {
    case 'checkout.session.completed': {
      const session = event.data.object as Stripe.Checkout.Session;
      const userId = session.client_reference_id;
      const subscriptionId =
        typeof session.subscription === 'string' ? session.subscription : session.subscription?.id;
      if (userId && subscriptionId) {
        await prisma.workerProfile.updateMany({
          where: { userId },
          data: { stripeSubscriptionId: subscriptionId, subscriptionStatus: 'TRIALING' },
        });
      }
      break;
    }
    case 'customer.subscription.updated':
    case 'customer.subscription.deleted': {
      const subscription = event.data.object as Stripe.Subscription;
      await prisma.workerProfile.updateMany({
        where: { stripeSubscriptionId: subscription.id },
        data: {
          subscriptionStatus: mapStripeStatus(subscription.status),
          currentPeriodEnd: new Date(subscription.current_period_end * 1000),
        },
      });
      break;
    }
    default:
      break;
  }

  res.status(200).json({ received: true });
}
```

In `backend/src/app.ts`, update the imports and register the raw-body route BEFORE `express.json()`:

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

  return app;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (9/9 — the 4 from Task 1 plus 5 new ones)

- [ ] **Step 5: Commit**

```bash
git add backend/src/app.ts backend/src/services/stripe.service.ts backend/src/controllers/subscriptions.controller.ts backend/tests/subscriptions.test.ts
git commit -m "feat: handle Stripe subscription lifecycle webhook events"
```

---

### Task 3: Invoice Tracking (invoice.paid / invoice.payment_failed)

**Files:**
- Modify: `backend/prisma/schema.prisma` (add `InvoiceStatus` enum + `Invoice` model + `WorkerProfile.invoices` back-relation, together in one migration)
- Create: `backend/prisma/migrations/<timestamp>_add_invoices/`
- Modify: `backend/src/controllers/subscriptions.controller.ts` (extend `handleWebhook`'s switch)
- Modify: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: `handleWebhook`'s existing `switch (event.type)` structure and `Prisma.PrismaClientKnownRequestError` P2002 pattern (established project-wide).
- Produces: `Invoice` model (`{ id, workerProfileId, stripeInvoiceId, amount, status, createdAt }`), populated automatically by this task's webhook cases. Task 5 (`listInvoices`) queries this table directly — no live Stripe call.

**IMPORTANT — Prisma relation-splitting bug to avoid:** add the `Invoice` model AND its `WorkerProfile.invoices` back-relation together in this one step, matching the established anti-pattern warning from prior plans.

- [ ] **Step 1: Update the schema**

In `backend/prisma/schema.prisma`, add a new enum after `SubscriptionStatus`:

```prisma
enum InvoiceStatus {
  PAID
  FAILED
}
```

Modify `WorkerProfile` to add a back-relation (after `currentPeriodEnd`):

```prisma
model WorkerProfile {
  id                   String             @id @default(uuid())
  userId               String             @unique
  user                 User               @relation(fields: [userId], references: [id], onDelete: Cascade)
  categoryId           String
  category             Category           @relation(fields: [categoryId], references: [id])
  trade                String
  bio                  String?
  serviceArea          String?
  visitFee             Decimal            @db.Decimal(10, 2)
  verificationStatus   VerificationStatus @default(UNSUBMITTED)
  govIdUrl             String?
  insuranceDocUrl      String?
  stripeCustomerId     String?            @unique
  stripeSubscriptionId String?            @unique
  subscriptionStatus   SubscriptionStatus @default(INACTIVE)
  currentPeriodEnd     DateTime?
  createdAt            DateTime           @default(now())
  updatedAt            DateTime           @updatedAt

  invoices Invoice[]

  @@map("worker_profiles")
}
```

Add a new `Invoice` model at the end of the file:

```prisma
model Invoice {
  id              String        @id @default(uuid())
  workerProfileId String
  workerProfile   WorkerProfile @relation(fields: [workerProfileId], references: [id], onDelete: Cascade)
  stripeInvoiceId String        @unique
  amount          Decimal       @db.Decimal(10, 2)
  status          InvoiceStatus
  createdAt       DateTime      @default(now())

  @@index([workerProfileId])
  @@map("invoices")
}
```

- [ ] **Step 2: Run the migration**

Run: `cd backend && npx prisma migrate dev --name add_invoices`
Expected: Prisma creates a new folder under `prisma/migrations/`, applies it, and prints "Your database is now in sync with your schema."

- [ ] **Step 3: Write the failing test**

Add to the end of `backend/tests/subscriptions.test.ts`:

```ts
describe('POST /api/subscriptions/webhook — invoices', () => {
  afterEach(async () => {
    await prisma.invoice.deleteMany({ where: { workerProfile: { user: { email } } } });
    await prisma.workerProfile.deleteMany({ where: { user: { email } } });
    await prisma.user.deleteMany({ where: { email } });
  });

  it('records a paid invoice on invoice.paid', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_invoice_test', subscriptionStatus: 'ACTIVE' },
    });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'invoice.paid',
      data: { object: { id: 'in_test123', subscription: 'sub_invoice_test', amount_paid: 500, amount_due: 500 } },
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const profile = await prisma.workerProfile.findUnique({ where: { userId: workerUserId } });
    const invoice = await prisma.invoice.findUnique({ where: { stripeInvoiceId: 'in_test123' } });
    expect(invoice).not.toBeNull();
    expect(invoice?.workerProfileId).toBe(profile?.id);
    expect(Number(invoice?.amount)).toBe(5);
    expect(invoice?.status).toBe('PAID');
  });

  it('records a failed invoice on invoice.payment_failed', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_invoice_fail_test', subscriptionStatus: 'ACTIVE' },
    });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'invoice.payment_failed',
      data: {
        object: { id: 'in_test456', subscription: 'sub_invoice_fail_test', amount_paid: 0, amount_due: 500 },
      },
    });

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const invoice = await prisma.invoice.findUnique({ where: { stripeInvoiceId: 'in_test456' } });
    expect(invoice?.status).toBe('FAILED');
    expect(Number(invoice?.amount)).toBe(5);
  });

  it('does not create a duplicate invoice for a repeated webhook event (idempotency)', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_invoice_dup_test', subscriptionStatus: 'ACTIVE' },
    });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValue({
      type: 'invoice.paid',
      data: { object: { id: 'in_dup_test', subscription: 'sub_invoice_dup_test', amount_paid: 500, amount_due: 500 } },
    });

    await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    const response = await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    expect(response.status).toBe(200);

    const invoices = await prisma.invoice.findMany({ where: { stripeInvoiceId: 'in_dup_test' } });
    expect(invoices).toHaveLength(1);
  });
});
```

- [ ] **Step 4: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts -t "invoices" --verbose`
Expected: FAIL — `invoice.paid`/`invoice.payment_failed` fall through the `default` case, so no `Invoice` row is ever created; `prisma.invoice.findUnique` returns `null`.

- [ ] **Step 5: Write minimal implementation**

In `backend/src/controllers/subscriptions.controller.ts`, update the `@prisma/client` import to add `Prisma` alongside the existing `SubscriptionStatus`, and add two new `case`s to `handleWebhook`'s switch, right before the `default` case:

```ts
import { Request, Response } from 'express';
import Stripe from 'stripe';
import { Prisma, SubscriptionStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import * as stripeService from '../services/stripe.service';
```

```ts
    case 'invoice.paid':
    case 'invoice.payment_failed': {
      const invoice = event.data.object as Stripe.Invoice;
      const subscriptionId =
        typeof invoice.subscription === 'string' ? invoice.subscription : invoice.subscription?.id;
      if (subscriptionId) {
        const profile = await prisma.workerProfile.findUnique({ where: { stripeSubscriptionId: subscriptionId } });
        if (profile) {
          const amountCents = event.type === 'invoice.paid' ? invoice.amount_paid : invoice.amount_due;
          try {
            await prisma.invoice.create({
              data: {
                workerProfileId: profile.id,
                stripeInvoiceId: invoice.id,
                amount: amountCents / 100,
                status: event.type === 'invoice.paid' ? 'PAID' : 'FAILED',
              },
            });
          } catch (error) {
            if (!(error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002')) {
              throw error;
            }
          }
        }
      }
      break;
    }
    default:
      break;
```

- [ ] **Step 6: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (12/12)

- [ ] **Step 7: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/subscriptions.controller.ts backend/tests/subscriptions.test.ts
git commit -m "feat: record invoice history from Stripe webhook events"
```

---

### Task 4: Get My Subscription

**Files:**
- Modify: `backend/src/controllers/subscriptions.controller.ts` (add `getMySubscription`)
- Modify: `backend/src/routes/subscriptions.routes.ts`
- Modify: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: `WorkerProfile.subscriptionStatus`/`currentPeriodEnd` from Task 1.
- Produces: `GET /api/subscriptions/me` returning `{ subscriptionStatus: SubscriptionStatus, currentPeriodEnd: string | null }`.

**Deliberately out of scope:** the approved design's "My Subscription" screen also shows a masked card number (e.g. `•••• 4242`) with an "Update" link. This plan does not track or return payment-method details — doing so needs either a `payment_method.attached` webhook case or a live Stripe API call, neither of which is required for the subscription to function correctly. Treat this as a UI-polish follow-up, not a gap to silently fix here.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/subscriptions.test.ts`:

```ts
describe('GET /api/subscriptions/me', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  it("returns the authenticated worker's subscription status", async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const token = signupResponse.body.token;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app).get('/api/subscriptions/me').set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.subscriptionStatus).toBe('INACTIVE');
    expect(response.body.currentPeriodEnd).toBeNull();
  });

  it('rejects a user with no worker profile', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });

    const response = await request(app)
      .get('/api/subscriptions/me')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
  });

  it('rejects unauthenticated requests', async () => {
    const response = await request(app).get('/api/subscriptions/me');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts -t "GET /api/subscriptions/me" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/subscriptions.controller.ts`, add at the end:

```ts
export async function getMySubscription(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: { subscriptionStatus: true, currentPeriodEnd: true },
  });

  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  res.status(200).json(profile);
}
```

In `backend/src/routes/subscriptions.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { startCheckout, getMySubscription } from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, startCheckout);
subscriptionsRouter.get('/me', requireAuth, getMySubscription);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (15/15)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/subscriptions.controller.ts backend/src/routes/subscriptions.routes.ts backend/tests/subscriptions.test.ts
git commit -m "feat: add endpoint to fetch a worker's own subscription status"
```

---

### Task 5: List Billing History

**Files:**
- Modify: `backend/src/controllers/subscriptions.controller.ts` (add `listInvoices`)
- Modify: `backend/src/routes/subscriptions.routes.ts`
- Modify: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: `Invoice` model from Task 3.
- Produces: `GET /api/subscriptions/invoices` returning `{ invoices: Invoice[], page: number, limit: number }`.

- [ ] **Step 1: Write the failing test**

Add to the end of `backend/tests/subscriptions.test.ts`:

```ts
describe('GET /api/subscriptions/invoices', () => {
  afterEach(async () => {
    await prisma.invoice.deleteMany({ where: { workerProfile: { user: { email } } } });
    await prisma.workerProfile.deleteMany({ where: { user: { email } } });
    await prisma.user.deleteMany({ where: { email } });
  });

  it("lists the authenticated worker's billing history, newest first", async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const token = signupResponse.body.token;
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_list_invoices_test', subscriptionStatus: 'ACTIVE' },
    });

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValueOnce({
      type: 'invoice.paid',
      data: {
        object: { id: 'in_list_1', subscription: 'sub_list_invoices_test', amount_paid: 500, amount_due: 500 },
      },
    });
    await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    (stripeService.constructWebhookEvent as jest.Mock).mockReturnValueOnce({
      type: 'invoice.paid',
      data: {
        object: { id: 'in_list_2', subscription: 'sub_list_invoices_test', amount_paid: 500, amount_due: 500 },
      },
    });
    await request(app)
      .post('/api/subscriptions/webhook')
      .set('Stripe-Signature', 'test-signature')
      .set('Content-Type', 'application/json')
      .send(Buffer.from('{}'));

    const response = await request(app)
      .get('/api/subscriptions/invoices')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.invoices).toHaveLength(2);
    expect(response.body.page).toBe(1);
    expect(response.body.limit).toBe(20);
  });

  it('returns an empty list for a worker with no invoices', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const token = signupResponse.body.token;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .get('/api/subscriptions/invoices')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.invoices).toEqual([]);
  });

  it('rejects a user with no worker profile', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });

    const response = await request(app)
      .get('/api/subscriptions/invoices')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts -t "GET /api/subscriptions/invoices" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/controllers/subscriptions.controller.ts`, add at the end:

```ts
export async function listInvoices(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const invoices = await prisma.invoice.findMany({
    where: { workerProfileId: profile.id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
  });

  res.status(200).json({ invoices, page, limit });
}
```

In `backend/src/routes/subscriptions.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { startCheckout, getMySubscription, listInvoices } from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, startCheckout);
subscriptionsRouter.get('/me', requireAuth, getMySubscription);
subscriptionsRouter.get('/invoices', requireAuth, listInvoices);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (18/18)

- [ ] **Step 5: Commit**

```bash
git add backend/src/controllers/subscriptions.controller.ts backend/src/routes/subscriptions.routes.ts backend/tests/subscriptions.test.ts
git commit -m "feat: add endpoint to list a worker's billing history"
```

---

### Task 6: Cancel Subscription

**Files:**
- Modify: `backend/src/services/stripe.service.ts` (add `cancelAtPeriodEnd`)
- Modify: `backend/src/controllers/subscriptions.controller.ts` (add `cancelSubscription`)
- Modify: `backend/src/routes/subscriptions.routes.ts`
- Modify: `backend/tests/subscriptions.test.ts`

**Interfaces:**
- Consumes: `WorkerProfile.stripeSubscriptionId` from Task 1.
- Produces: `POST /api/subscriptions/cancel` returning `{ message: string }`.

- [ ] **Step 1: Write the failing test**

Update the `jest.mock` factory near the top of `backend/tests/subscriptions.test.ts` to add `cancelAtPeriodEnd`:

```ts
jest.mock('../src/services/stripe.service', () => ({
  createCustomer: jest.fn().mockResolvedValue('cus_test123'),
  createCheckoutSession: jest.fn().mockResolvedValue('https://checkout.stripe.com/test-session'),
  constructWebhookEvent: jest.fn(),
  cancelAtPeriodEnd: jest.fn().mockResolvedValue({}),
}));
```

Then add this describe block at the end of the file:

```ts
describe('POST /api/subscriptions/cancel', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  it('cancels an active subscription at period end', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const token = signupResponse.body.token;
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.workerProfile.update({
      where: { userId: workerUserId },
      data: { stripeSubscriptionId: 'sub_cancel_test', subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app)
      .post('/api/subscriptions/cancel')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(stripeService.cancelAtPeriodEnd).toHaveBeenCalledWith('sub_cancel_test');
  });

  it('rejects cancellation when there is no active subscription', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });
    const token = signupResponse.body.token;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post('/api/subscriptions/cancel')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(409);
  });

  it('rejects a user with no worker profile', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
    });

    const response = await request(app)
      .post('/api/subscriptions/cancel')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `cd backend && npx jest tests/subscriptions.test.ts -t "POST /api/subscriptions/cancel" --verbose`
Expected: FAIL with 404 (route does not exist yet)

- [ ] **Step 3: Write minimal implementation**

In `backend/src/services/stripe.service.ts`, add at the end:

```ts
export async function cancelAtPeriodEnd(subscriptionId: string): Promise<Stripe.Subscription> {
  return getClient().subscriptions.update(subscriptionId, { cancel_at_period_end: true });
}
```

In `backend/src/controllers/subscriptions.controller.ts`, add at the end:

```ts
export async function cancelSubscription(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'No worker profile found for this user' });
    return;
  }

  if (!profile.stripeSubscriptionId) {
    res.status(409).json({ error: 'No active subscription to cancel' });
    return;
  }

  await stripeService.cancelAtPeriodEnd(profile.stripeSubscriptionId);

  res.status(200).json({ message: 'Subscription will be cancelled at the end of the current billing period' });
}
```

In `backend/src/routes/subscriptions.routes.ts`, update the import and add the route:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import {
  startCheckout,
  getMySubscription,
  listInvoices,
  cancelSubscription,
} from '../controllers/subscriptions.controller';

export const subscriptionsRouter = Router();

subscriptionsRouter.post('/checkout', requireAuth, startCheckout);
subscriptionsRouter.get('/me', requireAuth, getMySubscription);
subscriptionsRouter.get('/invoices', requireAuth, listInvoices);
subscriptionsRouter.post('/cancel', requireAuth, cancelSubscription);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `cd backend && npx jest tests/subscriptions.test.ts --verbose`
Expected: PASS (21/21)

- [ ] **Step 5: Commit**

```bash
git add backend/src/services/stripe.service.ts backend/src/controllers/subscriptions.controller.ts backend/src/routes/subscriptions.routes.ts backend/tests/subscriptions.test.ts
git commit -m "feat: add endpoint to cancel a worker subscription at period end"
```

---

## Final Verification

After all 6 tasks are complete:

1. Run the full suite: `cd backend && npm test` — expect all tests (63 existing + 21 new from this plan) to pass.
2. Run `npx prisma migrate status` — expect "Database schema is up to date!".
3. Confirm no code path in this plan charges a client or forwards money to a worker (`grep -rn "charges\." backend/src` should show no matches — only `customers`, `checkout.sessions`, `subscriptions`, and `webhooks` Stripe APIs are used).
4. Confirm no test in `tests/subscriptions.test.ts` requires real Stripe credentials (`grep -n "STRIPE_SECRET_KEY" backend/tests/subscriptions.test.ts` should show no matches — everything goes through the mocked `stripe.service`).
