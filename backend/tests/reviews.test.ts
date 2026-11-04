import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { validSlot } from './helpers/slot';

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
  await prisma.worker.update({ where: { id: workerId }, data: { subscriptionStatus: 'ACTIVE' } });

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

describe('GET /api/workers/:workerId/reviews/summary', () => {
  jest.setTimeout(120000);

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  // Signs up the fixture client + worker and leaves one client review per
  // entry in `ratings` (each on its own completed booking). Returns worker id.
  async function seedWorkerReviews(ratings: number[]): Promise<string> {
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
    await prisma.worker.update({ where: { id: workerId }, data: { subscriptionStatus: 'ACTIVE' } });
    const workerToken = await loginAndGetToken(workerEmail);

    for (const rating of ratings) {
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
      await request(app)
        .post(`/api/bookings/${created.body.id}/complete`)
        .set('Authorization', `Bearer ${workerToken}`)
        .send({ finalAmount: 100, cashConfirmed: true });
      await request(app)
        .post(`/api/bookings/${created.body.id}/review`)
        .set('Authorization', `Bearer ${clientToken}`)
        .send({ rating });
    }

    return workerId;
  }

  it('summary total matches the list count and distribution keeps zero-count stars', async () => {
    const workerId = await seedWorkerReviews([5, 5, 4, 2]);

    const summaryRes = await request(app).get(`/api/workers/${workerId}/reviews/summary`);
    expect(summaryRes.status).toBe(200);
    expect(summaryRes.body.total).toBe(4);
    expect(summaryRes.body.avgRating).toBeCloseTo(4.0, 5);
    expect(summaryRes.body.distribution).toEqual({ '1': 0, '2': 1, '3': 0, '4': 1, '5': 2 });

    const listRes = await request(app).get(`/api/workers/${workerId}/reviews`);
    expect(listRes.status).toBe(200);
    expect(listRes.body.reviews.length).toBe(summaryRes.body.total);
  });

  it('returns avgRating null, total 0 and an all-zero distribution for a worker with no reviews', async () => {
    const workerId = await seedWorkerReviews([]);

    const res = await request(app).get(`/api/workers/${workerId}/reviews/summary`);
    expect(res.status).toBe(200);
    expect(res.body.avgRating).toBeNull();
    expect(res.body.total).toBe(0);
    expect(res.body.distribution).toEqual({ '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 });
  });
});

describe('GET /api/clients/:clientId/reviews/summary', () => {
  jest.setTimeout(180000);

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  // Signs up the fixture client + worker and leaves one worker→client review
  // per entry in `ratings` (each on its own completed booking). Returns client id.
  async function seedClientReviews(ratings: number[]): Promise<string> {
    await cleanup();

    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Review Client',
      phone: '+15555550046',
      role: 'CLIENT',
    });
    const clientToken = clientSignup.body.token;
    const clientId = clientSignup.body.user.id;

    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Review Worker',
      phone: '+15555550047',
      role: 'WORKER',
    });
    const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({ where: { id: workerSignup.body.user.id }, data: { subscriptionStatus: 'ACTIVE' } });
    const workerToken = await loginAndGetToken(workerEmail);

    for (const rating of ratings) {
      const created = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          workerId: workerSignup.body.user.id,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Leak',
        });
      await request(app)
        .post(`/api/bookings/${created.body.id}/accept`)
        .set('Authorization', `Bearer ${workerToken}`);
      await request(app)
        .post(`/api/bookings/${created.body.id}/complete`)
        .set('Authorization', `Bearer ${workerToken}`)
        .send({ finalAmount: 100, cashConfirmed: true });
      await request(app)
        .post(`/api/bookings/${created.body.id}/worker-review`)
        .set('Authorization', `Bearer ${workerToken}`)
        .send({ rating });
    }

    return clientId;
  }

  it('summary total matches the list count and distribution keeps zero-count stars', async () => {
    const clientId = await seedClientReviews([5, 5, 4, 2]);

    const summaryRes = await request(app).get(`/api/clients/${clientId}/reviews/summary`);
    expect(summaryRes.status).toBe(200);
    expect(summaryRes.body.total).toBe(4);
    expect(summaryRes.body.avgRating).toBeCloseTo(4.0, 5);
    expect(summaryRes.body.distribution).toEqual({ '1': 0, '2': 1, '3': 0, '4': 1, '5': 2 });

    const listRes = await request(app).get(`/api/clients/${clientId}/reviews`);
    expect(listRes.status).toBe(200);
    expect(listRes.body.reviews.length).toBe(summaryRes.body.total);
  });

  it('returns avgRating null, total 0 and an all-zero distribution for a client with no reviews', async () => {
    const clientId = await seedClientReviews([]);

    const res = await request(app).get(`/api/clients/${clientId}/reviews/summary`);
    expect(res.status).toBe(200);
    expect(res.body.avgRating).toBeNull();
    expect(res.body.total).toBe(0);
    expect(res.body.distribution).toEqual({ '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 });
  });
});
