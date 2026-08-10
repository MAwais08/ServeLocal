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
