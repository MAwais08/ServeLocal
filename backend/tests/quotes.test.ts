import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { validSlot } from './helpers/slot';

const app = createApp();
const clientEmail = 'quote-client@example.com';
const workerEmail = 'quote-worker@example.com';
const otherEmail = 'quote-other@example.com';
const otherWorkerEmail = 'quote-worker-2@example.com';
const otherClientEmail = 'quote-client-2@example.com';
const ALL_TEST_EMAILS = [clientEmail, workerEmail, otherEmail, otherWorkerEmail, otherClientEmail];

const PHONES: Record<string, string> = {
  [clientEmail]: '+15555559201',
  [workerEmail]: '+15555559202',
  [otherEmail]: '+15555559203',
  [otherWorkerEmail]: '+15555559204',
  [otherClientEmail]: '+15555559205',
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

async function createGigForWorker(workerId: string, categoryId: string): Promise<string> {
  const gig = await prisma.gig.create({
    data: {
      workerId,
      categoryId,
      title: 'Drain Cleaning',
      description: 'Professional drain cleaning service.',
      price: 90.0,
      priceType: 'FIXED',
    },
  });
  return gig.id;
}

async function createJobPostForClient(token: string, categoryId: string): Promise<string> {
  const res = await request(app)
    .post('/api/job-posts')
    .set('Authorization', `Bearer ${token}`)
    .send({
      categoryId,
      title: 'Kitchen sink is leaking',
      description: 'Leaky pipe under the kitchen sink, dripping constantly.',
      address: '142 Market St, San Francisco',
      areaLabel: 'Market St area',
      urgency: 'ASAP',
      budgetMode: 'OPEN_TO_QUOTES',
    });
  return res.body.id;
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
  await prisma.worker.update({ where: { id: worker.userId }, data: { subscriptionStatus: 'ACTIVE' } });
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

  it('rejects tagging a quote with a gig belonging to a different worker', async () => {
    const { workerToken, conversationId } = await conversationFixture();
    const categoryId = await getCategoryId('Plumbing');
    const otherWorker = await createWorkerAndToken(otherWorkerEmail, 'Other Worker', categoryId);
    const otherWorkerGigId = await createGigForWorker(otherWorker.userId, categoryId);

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80, gigId: otherWorkerGigId });

    expect(response.status).toBe(400);
  });

  it('rejects tagging a quote with a job post belonging to a different client', async () => {
    const { clientToken, conversationId } = await conversationFixture();
    const categoryId = await getCategoryId('Plumbing');
    const otherClient = await createClientAndToken(otherClientEmail, 'Other Client');
    const otherClientJobPostId = await createJobPostForClient(otherClient.token, categoryId);

    const response = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ price: 80, jobPostId: otherClientJobPostId });

    expect(response.status).toBe(400);
  });

  it('does not supersede a still-pending quote tagged with a different gig in the same conversation', async () => {
    const { workerToken, workerId, conversationId } = await conversationFixture();
    const categoryId = await getCategoryId('Plumbing');
    const gigAId = await createGigForWorker(workerId, categoryId);
    const gigBId = await createGigForWorker(workerId, categoryId);

    const quoteA = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80, gigId: gigAId });
    expect(quoteA.status).toBe(201);

    const quoteB = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 95, gigId: gigBId });
    expect(quoteB.status).toBe(201);

    const stillPending = await prisma.quote.findUniqueOrThrow({ where: { id: quoteA.body.id } });
    expect(stillPending.status).toBe('PENDING');
  });

  it('does not supersede a quote that has already been turned into a booking', async () => {
    const { clientToken, workerToken, conversationId } = await conversationFixture();

    const firstQuote = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 80 });
    await request(app).post(`/api/quotes/${firstQuote.body.id}/accept`).set('Authorization', `Bearer ${clientToken}`);

    const bookingRes = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        quoteId: firstQuote.body.id,
        scheduledAt: validSlot(),
        address: '142 Market St, San Francisco',
        description: 'Kitchen sink is leaking',
      });
    expect(bookingRes.status).toBe(201);

    const secondQuote = await request(app)
      .post(`/api/conversations/${conversationId}/quotes`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 95 });
    expect(secondQuote.status).toBe(201);

    const bookedQuote = await prisma.quote.findUniqueOrThrow({ where: { id: firstQuote.body.id } });
    expect(bookedQuote.status).toBe('ACCEPTED');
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
