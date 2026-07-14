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

async function createCompletedBooking(): Promise<{ bookingId: string; clientToken: string; workerToken: string; workerId: string }> {
  const clientSignup = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Review Client',
    phone: '+15555550046',
  });
  const clientToken = clientSignup.body.token;

  const workerSignup = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Review Worker',
    phone: '+15555550047',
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

async function cleanup(): Promise<void> {
  await prisma.review.deleteMany({ where: { booking: { client: { email: clientEmail } } } });
  await prisma.booking.deleteMany({ where: { client: { email: clientEmail } } });
  await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail, outsiderEmail] } } });
}

describe('POST /api/bookings/:id/review', () => {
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

  it('lets the worker review the client on the same completed booking', async () => {
    const { bookingId, workerToken, clientToken } = await createCompletedBooking();

    const clientMe = await request(app).get('/api/users/me').set('Authorization', `Bearer ${clientToken}`);

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    expect(response.status).toBe(201);
    expect(response.body.targetId).toBe(clientMe.body.id);
  });

  it('rejects a second review from the same author on the same booking', async () => {
    const { bookingId, clientToken } = await createCompletedBooking();

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5 });

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 3 });

    expect(response.status).toBe(409);
  });

  it('rejects a review from a user who is not on the booking', async () => {
    const { bookingId } = await createCompletedBooking();

    const outsiderSignup = await request(app).post('/api/auth/signup').send({
      email: outsiderEmail,
      password: 'supersecret123',
      fullName: 'Outsider',
    phone: '+15555550048',
  });

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${outsiderSignup.body.token}`)
      .send({ rating: 5 });

    expect(response.status).toBe(403);
  });

  it('rejects a review on a booking that is not completed', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Review Client',
    phone: '+15555550049',
  });
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Review Worker',
    phone: '+15555550050',
  });
    const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({
        workerId: workerSignup.body.user.id,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    const response = await request(app)
      .post(`/api/bookings/${created.body.id}/review`)
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({ rating: 5 });

    expect(response.status).toBe(409);
  });

  it('rejects an invalid rating', async () => {
    const { bookingId, clientToken } = await createCompletedBooking();

    const response = await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 6 });

    expect(response.status).toBe(400);
  });
});

describe('GET /api/workers/:workerId/reviews', () => {
  afterEach(cleanup);

  it('lists only reviews where the worker is the target, not ones the worker wrote', async () => {
    const { bookingId, clientToken, workerToken, workerId } = await createCompletedBooking();

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ rating: 5, tags: ['On time'], comment: 'Great job!' });

    await request(app)
      .post(`/api/bookings/${bookingId}/review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ rating: 4, tags: ['Paid promptly'] });

    const response = await request(app).get(`/api/workers/${workerId}/reviews`);

    expect(response.status).toBe(200);
    expect(response.body.reviews).toHaveLength(1);
    expect(response.body.reviews[0].rating).toBe(5);
    expect(response.body.reviews[0].author.fullName).toBe('Review Client');

    // The client also received a review (from the worker) on this booking. Fetching
    // "reviews" for the client's own id via this same public worker-reviews endpoint
    // must NOT leak that client-directed review — the client is not a worker.
    const clientMe = await request(app).get('/api/users/me').set('Authorization', `Bearer ${clientToken}`);
    const clientReviewsResponse = await request(app).get(`/api/workers/${clientMe.body.id}/reviews`);

    expect(clientReviewsResponse.status).toBe(200);
    expect(clientReviewsResponse.body.reviews).toHaveLength(0);
  });

  it('returns an empty list for a worker with no reviews', async () => {
    const response = await request(app).get('/api/workers/00000000-0000-0000-0000-000000000000/reviews');

    expect(response.status).toBe(200);
    expect(response.body.reviews).toEqual([]);
  });
});
