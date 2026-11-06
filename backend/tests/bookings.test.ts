import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { signToken } from '../src/utils/jwt';
import { validSlot } from './helpers/slot';

// Staging DB round trips can take ~1s; fixtures make many.
jest.setTimeout(120000);

const app = createApp();
const clientEmail = 'booking-client@example.com';
const workerEmail = 'booking-worker@example.com';

async function cleanupTestBookings(): Promise<void> {
  await prisma.review.deleteMany({
    where: {
      OR: [
        { booking: { client: { email: { contains: 'booking' } } } },
        { booking: { worker: { email: { contains: 'booking' } } } },
      ],
    },
  });
  await prisma.booking.deleteMany({
    where: {
      OR: [
        { client: { email: { contains: 'booking' } } },
        { worker: { email: { contains: 'booking' } } },
      ],
    },
  });
  await prisma.worker.deleteMany({ where: { email: { contains: 'booking' } } });
  await prisma.client.deleteMany({ where: { email: { contains: 'booking' } } });
}

async function createClientAndToken(): Promise<string> {
  let client = await prisma.client.findUnique({ where: { email: clientEmail } });
  if (!client) {
    const res = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Booking Client',
      phone: '+15555550038',
    });
    if (res.body?.token) return res.body.token;
    client = await prisma.client.findUniqueOrThrow({ where: { email: clientEmail } });
  }
  return signToken({ userId: client.id, role: 'CLIENT' });
}

async function createWorkerUserId(): Promise<string> {
  let worker = await prisma.worker.findUnique({ where: { email: workerEmail } });
  if (worker) return worker.id;

  const signupRes = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Booking Worker',
    phone: '+15555550039',
    role: 'WORKER',
  });
  const workerToken = signupRes.body?.token || signToken({ userId: signupRes.body?.user?.id || 'temp', role: 'WORKER' });
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  await prisma.worker.updateMany({ where: { email: workerEmail }, data: { subscriptionStatus: 'ACTIVE' } });
  worker = await prisma.worker.findUnique({ where: { email: workerEmail } });
  return worker ? worker.id : (signupRes.body?.user?.id || '');
}

const otherWorkerEmail = 'booking-worker-other@example.com';

async function createOtherWorkerUserId(): Promise<string> {
  let worker = await prisma.worker.findUnique({ where: { email: otherWorkerEmail } });
  if (worker) return worker.id;

  const signupRes = await request(app).post('/api/auth/signup').send({
    email: otherWorkerEmail,
    password: 'supersecret123',
    fullName: 'Booking Worker Other',
    phone: '+15555550043',
    role: 'WORKER',
  });
  const workerToken = signupRes.body?.token || signToken({ userId: signupRes.body?.user?.id || 'temp', role: 'WORKER' });
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ categoryId: category.id, trade: 'Journeyman Plumber', visitFee: 60 });

  await prisma.worker.updateMany({ where: { email: otherWorkerEmail }, data: { subscriptionStatus: 'ACTIVE' } });
  worker = await prisma.worker.findUnique({ where: { email: otherWorkerEmail } });
  return worker ? worker.id : (signupRes.body?.user?.id || '');
}

async function createGigForWorker(workerId: string): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  const gig = await prisma.gig.create({
    data: {
      workerId,
      categoryId: category.id,
      title: 'Drain Cleaning',
      description: 'Professional drain cleaning service.',
      price: 90.0,
      priceType: 'FIXED',
    },
  });
  return gig.id;
}

describe('POST /api/bookings', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a booking for the authenticated client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(201);
    expect(response.body.status).toBe('PENDING');
    expect(response.body.workerId).toBe(workerId);
  });

  it('rejects booking a workerId that has no worker profile', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId: '00000000-0000-0000-0000-000000000000',
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(404);
  });

  it('rejects invalid input', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId: 'not-a-uuid', scheduledAt: 'not-a-date', address: '', description: '' });

    expect(response.status).toBe(400);
  });

  // Regression guard for the removed random-worker fallback: createBooking used
  // to substitute an arbitrary unsuspended worker when workerId was not a UUID.
  // The 'rejects invalid input' case above never reached that code — Zod rejects
  // it at 400 on the other fields — so this sends an otherwise-valid payload.
  it('rejects a well-formed request whose workerId is not a UUID with 404, never substituting another worker', async () => {
    const token = await createClientAndToken();
    await createWorkerUserId();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId: 'Marcus Johnson',
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(404);
    expect(response.body.booking).toBeUndefined();
  });

  it('rejects booking a suspended worker with 404', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();
    await prisma.worker.update({ where: { id: workerId }, data: { suspended: true } });

    try {
      const response = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St, San Francisco',
          description: 'Kitchen sink is leaking',
        });

      expect(response.status).toBe(404);
    } finally {
      await prisma.worker.update({ where: { id: workerId }, data: { suspended: false } });
    }
  });

  it('rejects a worker attempting to book themselves', async () => {
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(400);
  });

  it('rejects a nonexistent gigId with 404, not a 500', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        gigId: '00000000-0000-0000-0000-000000000000',
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(404);
  });

  it('rejects a gigId that belongs to a different worker than the one being booked', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const otherWorkerId = await createOtherWorkerUserId();
    const otherWorkerGigId = await createGigForWorker(otherWorkerId);

    const response = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        gigId: otherWorkerGigId,
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(400);
  });
});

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
        scheduledAt: validSlot(),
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
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });

    expect(response.status).toBe(409);
  });

  it('rejects booking the same quote twice', async () => {
    const { clientToken, quoteId } = await acceptedQuoteFixture();
    const payload = {
      quoteId,
      scheduledAt: validSlot(),
      address: '142 Market St, San Francisco',
      description: 'Kitchen sink is leaking',
    };
    await request(app).post('/api/bookings').set('Authorization', `Bearer ${clientToken}`).send(payload);

    const response = await request(app).post('/api/bookings').set('Authorization', `Bearer ${clientToken}`).send(payload);

    expect(response.status).toBe(409);
  });
});

describe('GET /api/bookings/mine', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it('pages the list: limit caps the page and hasMore says whether another exists', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();
    for (let i = 0; i < 3; i++) {
      await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({ workerId, scheduledAt: validSlot(), address: '142 Market St', description: `Paging ${i}` });
    }
    const first = await request(app).get('/api/bookings/mine?limit=2').set('Authorization', `Bearer ${token}`);
    expect(first.body.bookings).toHaveLength(2);
    expect(first.body.hasMore).toBe(true);
    const second = await request(app).get('/api/bookings/mine?limit=2&page=2').set('Authorization', `Bearer ${token}`);
    expect(second.body.bookings).toHaveLength(1);
    expect(second.body.hasMore).toBe(false);
  }, 60000);

  it(
    'lists only the authenticated client\'s bookings, filtered by status group',
    async () => {
      const token = await createClientAndToken();
      const workerId = await createWorkerUserId();

      await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });

      const upcoming = await request(app)
        .get('/api/bookings/mine?status=upcoming')
        .set('Authorization', `Bearer ${token}`);

      expect(upcoming.status).toBe(200);
      expect(upcoming.body.bookings).toHaveLength(1);

      const past = await request(app)
        .get('/api/bookings/mine?status=past')
        .set('Authorization', `Bearer ${token}`);

      expect(past.status).toBe(200);
      expect(past.body.bookings).toHaveLength(0);
    }
  );
});

describe('GET /api/bookings/:id', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it('returns the booking to its own client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .get(`/api/bookings/${created.body.id}`)
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.id).toBe(created.body.id);
  });

  it('never exposes private account fields of either party', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = signToken({ userId: workerId, role: 'WORKER' });

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ workerId, scheduledAt: validSlot(), address: '142 Market St', description: 'Leak' });

    const responses = [
      created.body,
      (await request(app).get(`/api/bookings/${created.body.id}`).set('Authorization', `Bearer ${clientToken}`)).body,
      (await request(app).get('/api/bookings/mine?status=all').set('Authorization', `Bearer ${clientToken}`)).body.bookings[0],
      (await request(app).get('/api/bookings/worker/mine?status=all').set('Authorization', `Bearer ${workerToken}`)).body.bookings[0],
    ];

    const forbidden = ['passwordHash', 'firebaseUid', 'email', 'govIdUrl', 'insuranceDocUrl', 'stripeCustomerId', 'stripeSubscriptionId'];
    for (const body of responses) {
      for (const party of [body.worker, body.client]) {
        expect(party).toBeTruthy();
        for (const key of forbidden) expect(party).not.toHaveProperty(key);
        // A pending booking does not reveal phone numbers yet.
        expect(party.phone).toBeNull();
      }
    }

    // The client sees their full address; the worker only the area until they accept.
    expect(responses[1].address).toBe('142 Market St');
    expect(responses[3].address).not.toContain('142 Market St');
    // Seven sequential round trips to the remote DB; the global 25s budget is for single-request tests.
  }, 90_000);

  it(
    'rejects a request from a user who is neither the client nor the worker',
    async () => {
      const token = await createClientAndToken();
      const workerId = await createWorkerUserId();

      const created = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });

      const outsiderSignup = await request(app).post('/api/auth/signup').send({
        email: 'booking-outsider@example.com',
        password: 'supersecret123',
        fullName: 'Outsider',
    phone: '+15555550040',
  });

      expect(outsiderSignup.status).toBe(201);
      const outsiderToken = outsiderSignup.body.token;

      const response = await request(app)
        .get(`/api/bookings/${created.body.id}`)
        .set('Authorization', `Bearer ${outsiderToken}`);

      expect(response.status).toBe(403);
    }
  );
});

describe('POST /api/bookings/:id/cancel', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it('cancels a pending booking for its own client', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${token}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/cancel`)
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  });

  it(
    'rejects cancelling someone else\'s booking',
    async () => {
      const token = await createClientAndToken();
      const workerId = await createWorkerUserId();

      const created = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });

      const outsiderSignup = await request(app).post('/api/auth/signup').send({
        email: 'booking-cancel-outsider@example.com',
        password: 'supersecret123',
        fullName: 'Outsider',
    phone: '+15555550041',
  });

      const response = await request(app)
        .post(`/api/bookings/${created.body.id}/cancel`)
        .set('Authorization', `Bearer ${outsiderSignup.body.token}`);

      expect(response.status).toBe(403);

      await prisma.client.deleteMany({ where: { email: 'booking-cancel-outsider@example.com' } });
      await prisma.worker.deleteMany({ where: { email: 'booking-cancel-outsider@example.com' } });
    }
  );

  it(
    'rejects cancelling an already-cancelled booking',
    async () => {
      const token = await createClientAndToken();
      const workerId = await createWorkerUserId();

      const created = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${token}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });

      await request(app)
        .post(`/api/bookings/${created.body.id}/cancel`)
        .set('Authorization', `Bearer ${token}`);

      const response = await request(app)
        .post(`/api/bookings/${created.body.id}/cancel`)
        .set('Authorization', `Bearer ${token}`);

      expect(response.status).toBe(409);
    }
  );
});

async function loginAndGetToken(email: string): Promise<string> {
  const res = await request(app).post('/api/auth/login').send({ email, password: 'supersecret123' });
  return res.body.token;
}

describe('GET /api/bookings/worker/mine', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it(
    "lists only the authenticated worker's jobs, filtered by status group",
    async () => {
      const clientToken = await createClientAndToken();
      const workerId = await createWorkerUserId();
      const workerToken = await loginAndGetToken(workerEmail);

      await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          workerId,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });

      const pending = await request(app)
        .get('/api/bookings/worker/mine?status=pending')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(pending.status).toBe(200);
      expect(pending.body.bookings).toHaveLength(1);

      const upcoming = await request(app)
        .get('/api/bookings/worker/mine?status=upcoming')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(upcoming.status).toBe(200);
      expect(upcoming.body.bookings).toHaveLength(0);

      const completed = await request(app)
        .get('/api/bookings/worker/mine?status=completed')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(completed.status).toBe(200);
      expect(completed.body.bookings).toHaveLength(0);
    }
  );

  it('does not return another worker\'s jobs', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const outsiderSignup = await request(app).post('/api/auth/signup').send({
      email: 'booking-worker-outsider@example.com',
      password: 'supersecret123',
      fullName: 'Outsider',
    phone: '+15555550042',
  });

    const response = await request(app)
      .get('/api/bookings/worker/mine?status=pending')
      .set('Authorization', `Bearer ${outsiderSignup.body.token}`);

    expect(response.status).toBe(200);
    expect(response.body.bookings).toHaveLength(0);

    await prisma.client.deleteMany({ where: { email: 'booking-worker-outsider@example.com' } });
    await prisma.worker.deleteMany({ where: { email: 'booking-worker-outsider@example.com' } });
  });
});

describe('POST /api/bookings/:id/accept', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it('confirms a pending booking for its assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CONFIRMED');
  });

  it('rejects accept from a user who is not the assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(403);
  });

  it('rejects accepting an already-confirmed booking', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(409);
  });
});

describe('POST /api/bookings/:id/decline', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  it('cancels a pending booking when declined by its assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  });

  it('rejects decline from a user who is not the assigned worker', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(403);
  });

  it('rejects declining a booking that is already confirmed', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(409);
  });
});

describe('POST /api/bookings/:id/complete', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  async function createConfirmedBooking(): Promise<{ bookingId: string; workerToken: string; clientToken: string }> {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    return { bookingId: created.body.id, workerToken, clientToken };
  }

  it('completes a confirmed booking and records the amount collected', async () => {
    const { bookingId, workerToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('COMPLETED');
    expect(Number(response.body.finalAmount)).toBe(170);
    expect(response.body.cashConfirmed).toBe(true);
  });

  it('rejects completion when cashConfirmed is false', async () => {
    const { bookingId, workerToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: false });

    expect(response.status).toBe(400);
  });

  it('rejects completion from a user who is not the assigned worker', async () => {
    const { bookingId, clientToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(403);
  });

  it('rejects completing a booking that is still pending', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    expect(response.status).toBe(409);
  });

  it('rejects a finalAmount exceeding the Decimal(10,2) column max', async () => {
    const { bookingId, workerToken } = await createConfirmedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 100000000, cashConfirmed: true });

    expect(response.status).toBe(400);
  });
});

describe('POST /api/bookings/:id/decline-reschedule', () => {
  afterEach(async () => {
    await cleanupTestBookings();
  });

  const ORIGINAL_SCHEDULED_AT = validSlot();

  async function createBookingWithProposal(): Promise<{
    bookingId: string;
    clientToken: string;
    workerToken: string;
  }> {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();
    const workerToken = await loginAndGetToken(workerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: ORIGINAL_SCHEDULED_AT,
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/reschedule`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ proposedAt: validSlot() });

    return { bookingId: created.body.id, clientToken, workerToken };
  }

  it('rejects decline-reschedule from a caller who is not the client', async () => {
    const { bookingId, workerToken } = await createBookingWithProposal();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/decline-reschedule`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(response.status).toBe(403);
    expect(response.body.error).toMatch(/client/i);
  });

  it('returns 409 when the booking has no active reschedule proposal', async () => {
    const clientToken = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: ORIGINAL_SCHEDULED_AT,
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/decline-reschedule`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(409);
    expect(response.body.error).toBe('No active reschedule proposal found on this booking');
  });

  it('clears proposedAt while leaving status PENDING and scheduledAt unchanged', async () => {
    const { bookingId, clientToken } = await createBookingWithProposal();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/decline-reschedule`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.proposedAt).toBeNull();
    expect(response.body.status).toBe('PENDING');
    expect(new Date(response.body.scheduledAt).toISOString()).toBe(ORIGINAL_SCHEDULED_AT);
  });
});
