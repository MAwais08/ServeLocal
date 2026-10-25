import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

jest.mock('../src/services/stripe.service', () => ({
  createCustomer: jest.fn().mockResolvedValue('cus_test123'),
  createCheckoutSession: jest.fn().mockResolvedValue('https://checkout.stripe.com/test-session'),
  constructWebhookEvent: jest.fn(),
  cancelAtPeriodEnd: jest.fn().mockResolvedValue({}),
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
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });

    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550051',
      role: 'WORKER',
    });
    token = signupResponse.body.token;
    jest.clearAllMocks();
  });

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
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

  it('offers the free trial only to a worker who has never subscribed', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await request(app).post('/api/subscriptions/checkout').set('Authorization', `Bearer ${token}`);
    expect(stripeService.createCheckoutSession).toHaveBeenLastCalledWith(expect.any(String), expect.any(String), true);

    await prisma.worker.update({ where: { email }, data: { stripeSubscriptionId: `sub_trial_used_${Date.now()}` } });
    await request(app).post('/api/subscriptions/checkout').set('Authorization', `Bearer ${token}`);
    expect(stripeService.createCheckoutSession).toHaveBeenLastCalledWith(expect.any(String), expect.any(String), false);
  }, 60_000);

  it('rejects checkout for a user with no worker profile', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: 'client-checkout-test@example.com',
      password: 'supersecret123',
      fullName: 'Client Only',
      phone: '+15555550099',
      role: 'CLIENT',
    });
    const response = await request(app)
      .post('/api/subscriptions/checkout')
      .set('Authorization', `Bearer ${clientSignup.body.token}`);

    expect(response.status).toBe(404);
    await prisma.client.deleteMany({ where: { email: 'client-checkout-test@example.com' } });
  });

  it('rejects unauthenticated requests', async () => {
    const response = await request(app).post('/api/subscriptions/checkout');

    expect(response.status).toBe(401);
  });
});

describe('POST /api/subscriptions/webhook', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it('activates a trial on checkout.session.completed', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550052',
      role: 'WORKER',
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

    const profile = await prisma.worker.findUnique({ where: { id: workerUserId } });
    expect(profile?.stripeSubscriptionId).toBe('sub_test123');
    expect(profile?.subscriptionStatus).toBe('TRIALING');
  });

  it('updates status on customer.subscription.updated', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550053',
      role: 'WORKER',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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

    const profile = await prisma.worker.findUnique({ where: { id: workerUserId } });
    expect(profile?.subscriptionStatus).toBe('ACTIVE');
    expect(profile?.currentPeriodEnd).not.toBeNull();
  });

  it('marks the subscription cancelled on customer.subscription.deleted', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550054',
      role: 'WORKER',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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

    const profile = await prisma.worker.findUnique({ where: { id: workerUserId } });
    expect(profile?.subscriptionStatus).toBe('CANCELED');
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

describe('GET /api/subscriptions/me', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it("returns the authenticated worker's subscription status", async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550055',
      role: 'WORKER',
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
      email: 'client-me-test@example.com',
      password: 'supersecret123',
      fullName: 'Client Only',
      phone: '+15555550098',
      role: 'CLIENT',
    });

    const response = await request(app)
      .get('/api/subscriptions/me')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
    await prisma.client.deleteMany({ where: { email: 'client-me-test@example.com' } });
  });

  it('rejects unauthenticated requests', async () => {
    const response = await request(app).get('/api/subscriptions/me');

    expect(response.status).toBe(401);
  });
});

describe('POST /api/subscriptions/webhook — invoices', () => {
  afterEach(async () => {
    await prisma.invoice.deleteMany({ where: { worker: { email } } });
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it('records a paid invoice on invoice.paid', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550057',
      role: 'WORKER',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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

    const profile = await prisma.worker.findUnique({ where: { id: workerUserId } });
    const invoice = await prisma.invoice.findUnique({ where: { stripeInvoiceId: 'in_test123' } });
    expect(invoice).not.toBeNull();
    expect(invoice?.workerId).toBe(profile?.id);
    expect(Number(invoice?.amount)).toBe(5);
    expect(invoice?.status).toBe('PAID');
  });

  it('records a failed invoice on invoice.payment_failed', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550058',
      role: 'WORKER',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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
    expect(invoice?.status).toBe('OPEN');
    expect(Number(invoice?.amount)).toBe(5);
  });

  it('does not create a duplicate invoice for a repeated webhook event (idempotency)', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550059',
      role: 'WORKER',
    });
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signupResponse.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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

    const count = await prisma.invoice.count({ where: { stripeInvoiceId: 'in_dup_test' } });
    expect(count).toBe(1);
  });
});

describe('GET /api/subscriptions/invoices', () => {
  afterEach(async () => {
    await prisma.invoice.deleteMany({ where: { worker: { email } } });
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it("lists the authenticated worker's billing history, newest first", async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550060',
      role: 'WORKER',
    });
    const token = signupResponse.body.token;
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.invoice.createMany({
      data: [
        { workerId: workerUserId, stripeInvoiceId: 'in_list_1', amount: 5, status: 'PAID', createdAt: new Date('2026-01-01') },
        { workerId: workerUserId, stripeInvoiceId: 'in_list_2', amount: 5, status: 'PAID', createdAt: new Date('2026-02-01') },
      ],
    });

    const response = await request(app)
      .get('/api/subscriptions/invoices')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.invoices).toHaveLength(2);
    expect(response.body.invoices[0].stripeInvoiceId).toBe('in_list_2');
    expect(response.body.invoices[1].stripeInvoiceId).toBe('in_list_1');
  });

  it('returns an empty list for a worker with no invoices', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550061',
      role: 'WORKER',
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
      email: 'client-invoices-test@example.com',
      password: 'supersecret123',
      fullName: 'Client Only',
      phone: '+15555550097',
      role: 'CLIENT',
    });

    const response = await request(app)
      .get('/api/subscriptions/invoices')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
    await prisma.client.deleteMany({ where: { email: 'client-invoices-test@example.com' } });
  });
});

describe('POST /api/subscriptions/cancel', () => {
  afterEach(async () => {
    // Only this describe's own fixture — the DB is shared staging, a broad filter wipes real rows.
    await prisma.client.deleteMany({ where: { email: 'client-cancel-test@example.com' } });
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it('cancels an active subscription at period end', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker',
      phone: '+15555550063',
      role: 'WORKER',
    });
    const token = signupResponse.body.token;
    const workerUserId = signupResponse.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    await prisma.worker.update({
      where: { id: workerUserId },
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
      phone: '+15555550064',
      role: 'WORKER',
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
      email: 'client-cancel-test@example.com',
      password: 'supersecret123',
      fullName: 'Client Only',
      phone: '+15555550096',
      role: 'CLIENT',
    });

    const response = await request(app)
      .post('/api/subscriptions/cancel')
      .set('Authorization', `Bearer ${signupResponse.body.token}`);

    expect(response.status).toBe(404);
    await prisma.client.deleteMany({ where: { email: 'client-cancel-test@example.com' } });
  });
});

describe('POST /api/subscriptions/mock-trial', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it('activates 30-day free trial for worker profile', async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Subscription Worker Trial',
      phone: '+15555550065',
      role: 'WORKER',
    });
    const token = signupResponse.body.token;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post('/api/subscriptions/mock-trial')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.subscriptionStatus).toBe('TRIALING');
    expect(response.body.currentPeriodEnd).toBeDefined();
  });

  it('is not mounted when NODE_ENV=production', async () => {
    const saved = { ...process.env };
    // Production boot refuses to start without these (see env.ts); dummy values suffice here.
    Object.assign(process.env, {
      NODE_ENV: 'production',
      CLOUDINARY_CLOUD_NAME: 'x',
      CLOUDINARY_API_KEY: 'x',
      CLOUDINARY_API_SECRET: 'x',
      STRIPE_SECRET_KEY: 'x',
      STRIPE_WEBHOOK_SECRET: 'x',
      STRIPE_PRICE_ID: 'x',
      FIREBASE_SERVICE_ACCOUNT_KEY: 'x',
      CORS_ORIGINS: 'https://admin.example.com',
    });
    let prodApp: ReturnType<typeof createApp> | undefined;
    try {
      jest.isolateModules(() => {
        prodApp = require('../src/app').createApp();
      });
    } finally {
      process.env = saved;
    }

    // Unauthenticated: a mounted route would answer 401, an unmounted one 404.
    const response = await request(prodApp!).post('/api/subscriptions/mock-trial');
    expect(response.status).toBe(404);
  });
});
