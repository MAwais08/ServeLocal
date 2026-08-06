import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'review-client@example.com';
const workerEmail = 'review-worker@example.com';
const outsiderEmail = 'review-outsider@example.com';

async function loginAndGetToken(email: string): Promise<string> {
  const res = await request(app).post('/api/auth/login').send({ email, password: 'supersecret123' });
  return res.body.token;
}

async function cleanup(): Promise<void> {
  await prisma.review.deleteMany({});
  await prisma.workerReview.deleteMany({});
  await prisma.booking.deleteMany({});
  await prisma.client.deleteMany({ where: { email: { in: [clientEmail, workerEmail, outsiderEmail] } } });
  await prisma.worker.deleteMany({ where: { email: { in: [clientEmail, workerEmail, outsiderEmail] } } });
}

async function createCompletedBooking(): Promise<{ bookingId: string; clientToken: string; workerToken: string; workerId: string }> {
  await cleanup();

  const clientSignup = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Review Client',
    phone: '+15555550046',
    role: 'CLIENT',
  });
  const clientToken = clientSignup.body.token;

  const workerSignup = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Review Worker',
    phone: '+15555550047',
    role: 'WORKER',
  });
  const workerId = workerSignup.body.user.id;
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${workerSignup.body.token}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  const workerToken = await loginAndGetToken(workerEmail);

  const created = await request(app)
    .post('/api/bookings')
    .set('Authorization', `Bearer ${clientToken}`)
    .send({
      workerId,
      scheduledAt: '2026-08-01T09:00:00.000Z',
      address: '142 Market St',
      description: 'Leak',
    });

  await request(app)
    .post(`/api/bookings/${created.body.id}/accept`)
    .set('Authorization', `Bearer ${workerToken}`);

  await request(app)
    .post(`/api/bookings/${created.body.id}/complete`)
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ finalAmount: 170, cashConfirmed: true });

  return { bookingId: created.body.id, clientToken, workerToken, workerId };
}

describe('POST /api/bookings/:id/review and /worker-review', () => {
  jest.setTimeout(60000);

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lets the client review the worker on a completed booking', async () => {
    const { bookingId, clientToken, workerId } = await createCompletedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5, tags: ['On time', 'Professional'], comment: 'Great job!' });

    expect(response.status).toBe(201);
    expect(response.body.rating).toBe(5);
    expect(response.body.targetId).toBe(workerId);
  });

  it('rejects a worker posting to the client-only /review endpoint', async () => {
    const { bookingId, workerToken } = await createCompletedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    expect(response.status).toBe(403);
  });

  it('lets the worker review the client via the separate /worker-review endpoint', async () => {
    const { bookingId, workerToken, clientToken } = await createCompletedBooking();

    const clientMe = await request(app).get('/api/users/me').set('Authorization', `Bearer ${clientToken}`);

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/worker-review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    expect(response.status).toBe(201);
    expect(response.body.clientId).toBe(clientMe.body.id);
  });

  it('lists reviews for a worker and a client via their separate listing endpoints', async () => {
    const { bookingId, clientToken, workerToken, workerId } = await createCompletedBooking();
    const clientMe = await request(app).get('/api/users/me').set('Authorization', `Bearer ${clientToken}`);

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5, tags: ['Punctual'], comment: 'Awesome service' });

    await request(app)
      .post(`/api/bookings/${bookingId}/worker-review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 5, tags: ['Great client'], comment: 'Pleasure working with them' });

    const workerRes = await request(app).get(`/api/workers/${workerId}/reviews`);
    expect(workerRes.status).toBe(200);
    expect(workerRes.body.reviews.length).toBe(1);
    expect(workerRes.body.reviews[0].rating).toBe(5);
    expect(workerRes.body.reviews[0].author.fullName).toBe('Review Client');

    const clientRes = await request(app).get(`/api/clients/${clientMe.body.id}/reviews`);
    expect(clientRes.status).toBe(200);
    expect(clientRes.body.reviews.length).toBe(1);
    expect(clientRes.body.reviews[0].rating).toBe(5);
    expect(clientRes.body.reviews[0].worker.fullName).toBe('Review Worker');
  });
});
