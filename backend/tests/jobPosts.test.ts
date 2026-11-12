import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { createTestAdmin } from './helpers/admin';

// Staging DB round trips are slow and these fixtures make many.
jest.setTimeout(120000);

const app = createApp();
const clientEmail = 'jobpost-client@example.com';
const workerEmail = 'jobpost-worker@example.com';
const otherClientEmail = 'jobpost-other-client@example.com';
const adminEmail = 'jobpost-admin@example.com';
const ALL_TEST_EMAILS = [clientEmail, workerEmail, otherClientEmail, adminEmail];

async function getCategoryId(name: string): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name } });
  return category.id;
}

const JOB_POST_TEST_PHONES: Record<string, string> = {
  [clientEmail]: '+15555559091',
  [workerEmail]: '+15555559092',
  [otherClientEmail]: '+15555559093',
};

async function createUserAndToken(email: string, fullName: string, role?: string): Promise<{ token: string; userId: string }> {
  const res = await request(app)
    .post('/api/auth/signup')
    .send({ email, password: 'supersecret123', fullName, phone: JOB_POST_TEST_PHONES[email] ?? '+15555559099', role });
  return { token: res.body.token, userId: res.body.user.id };
}

async function createAdminAndToken(): Promise<{ token: string; userId: string }> {
  const admin = await createTestAdmin('jobpost-admin@servlocal.test');
  return { token: admin.token, userId: admin.id };
}

async function createEligibleWorkerAndToken(
  email: string,
  fullName: string,
  categoryId: string
): Promise<{ token: string; userId: string }> {
  const res = await request(app)
    .post('/api/auth/signup')
    .send({ email, password: 'supersecret123', fullName, phone: JOB_POST_TEST_PHONES[email] ?? '+15555559099', role: 'WORKER' });
  const token = res.body.token;
  const userId = res.body.user.id;
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
  await prisma.worker.update({
    where: { id: userId },
    data: { verificationStatus: 'APPROVED', subscriptionStatus: 'ACTIVE' },
  });
  return { token, userId };
}

function validJobPostPayload(categoryId: string): Record<string, unknown> {
  return {
    categoryId,
    title: 'Kitchen sink is leaking',
    description: 'Leaky pipe under the kitchen sink, dripping constantly.',
    address: '142 Market St, San Francisco',
    areaLabel: 'Market St area',
    urgency: 'ASAP',
    budgetMode: 'OPEN_TO_QUOTES',
  };
}

async function cleanupJobPostFixtures(): Promise<void> {
  await prisma.admin.deleteMany({ where: { email: 'jobpost-admin@servlocal.test' } });
  await prisma.appointmentRequest.deleteMany({});
  await prisma.booking.deleteMany({
    where: {
      OR: [
        { client: { email: { in: ALL_TEST_EMAILS } } },
        { worker: { email: { in: ALL_TEST_EMAILS } } },
      ],
    },
  });
  await prisma.message.deleteMany({});
  await prisma.conversation.deleteMany({});
  await prisma.jobOffer.deleteMany({});
  await prisma.jobPost.deleteMany({});
  await prisma.client.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
  await prisma.worker.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
}

describe('POST /api/job-posts', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a job post for the authenticated client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    expect(response.status).toBe(201);
    expect(response.body.title).toBe('Kitchen sink is leaking');
    expect(response.body.status).toBe('ACTIVE');
    expect(response.body.clientId).toBe(client.userId);
  });

  it('never publishes the street as the public area', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const leaked = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), address: '12 Maple St Austin TX 78701', areaLabel: '12 Maple St Austin TX 78701' });
    expect(leaked.status).toBe(201);
    expect(leaked.body.areaLabel).toBe('Local area');

    const fine = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), areaLabel: 'Austin, TX 78701' });
    expect(fine.body.areaLabel).toBe('Austin, TX 78701');
  });

  it('rejects a nonexistent categoryId', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload('00000000-0000-0000-0000-000000000000'));

    expect(response.status).toBe(400);
  });

  it('rejects SET_RANGE budget mode without budgetMin/budgetMax', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), budgetMode: 'SET_RANGE' });

    expect(response.status).toBe(400);
  });

  it('accepts a SET_RANGE budget with valid min/max', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(categoryId), budgetMode: 'SET_RANGE', budgetMin: 250, budgetMax: 350 });

    expect(response.status).toBe(201);
    expect(Number(response.body.budgetMin)).toBe(250);
    expect(Number(response.body.budgetMax)).toBe(350);
  });

  it('rejects an admin account posting a job', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const admin = await createAdminAndToken();

    const response = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${admin.token}`)
      .send(validJobPostPayload(categoryId));

    expect(response.status).toBe(400);
  });
});

describe('POST /api/job-posts/:id/cancel', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('cancels an active job post owned by the caller', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('CANCELLED');
  });

  it('rejects cancellation by a non-owner', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects cancelling an already-cancelled job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(409);
  });
});

describe('GET /api/job-posts/:id', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns the full job post, including address, to its owning client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.address).toBe('142 Market St, San Francisco');
    expect(response.body.offers).toEqual([]);
  });

  it('returns public fields without the address to a gated worker, with hasOffered false', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.address).toBeUndefined();
    expect(response.body.offers).toBeUndefined();
    expect(response.body.hasOffered).toBe(false);
  });

  it('rejects a non-gated worker (no worker profile at all)', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .get(`/api/job-posts/${createRes.body.id}`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('returns 404 for a nonexistent job post', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app)
      .get('/api/job-posts/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(404);
  });
});

describe('GET /api/job-posts/my-jobs (Client Job Posts)', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lists all job posts belonging to the authenticated client', async () => {
    const plumbingId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(plumbingId));
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${otherClient.token}`)
      .send(validJobPostPayload(plumbingId));

    const response = await request(app)
      .get('/api/job-posts/my-jobs')
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.jobPosts).toHaveLength(1);
    expect(response.body.jobPosts[0].clientId).toBe(client.userId);
  });
});

describe('GET /api/job-posts (Job Board)', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it("lists active job posts in the worker's own category", async () => {
    const plumbingId = await getCategoryId('Plumbing');
    const electricalId = await getCategoryId('Electrical');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', plumbingId);
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(plumbingId));
    await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send({ ...validJobPostPayload(electricalId), categoryId: electricalId });

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.jobPosts).toHaveLength(1);
    expect(response.body.jobPosts[0].categoryId).toBe(plumbingId);
    expect(response.body.jobPosts[0].address).toBeUndefined();
    expect(response.body.jobPosts[0].hasOffered).toBe(false);
  });

  it('excludes non-ACTIVE job posts', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const createRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${createRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${worker.token}`);

    expect(response.status).toBe(200);
    expect(response.body.jobPosts).toHaveLength(0);
  });

  it('rejects a worker who is not yet verified', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const { token, userId } = await createUserAndToken(workerEmail, 'Marcus Worker', 'WORKER');
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
    await prisma.worker.update({ where: { id: userId }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(403);
  });

  it('rejects a caller with no worker profile at all', async () => {
    const client = await createUserAndToken(clientEmail, 'Jenna Client');

    const response = await request(app).get('/api/job-posts').set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/job-posts/:id/offers', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('sends an offer, creates a conversation, and posts a quote-card message', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'I can come today at 4 PM.' });

    expect(response.status).toBe(201);
    expect(Number(response.body.price)).toBe(95);
    expect(response.body.status).toBe('PENDING');

    const messagesRes = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${client.token}`);
    expect(messagesRes.body.conversations).toHaveLength(1);
    expect(messagesRes.body.conversations[0].lastMessage.jobOffer.id).toBe(response.body.id);
  });

  it('rejects a duplicate offer from the same worker on the same job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'First offer' });

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 90, estimatedMinutes: 40, message: 'Second offer' });

    expect(response.status).toBe(409);
  });

  it('rejects an offer on a non-ACTIVE job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/cancel`)
      .set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Too late?' });

    expect(response.status).toBe(409);
  });

  it('rejects an offer from a worker who is not verified', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const { token: workerToken } = await createUserAndToken(workerEmail, 'Marcus Worker');
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ categoryId, trade: 'Test Trade', visitFee: 50 });
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));

    const response = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Not verified yet' });

    expect(response.status).toBe(403);
  });
});

describe('POST /api/offers/:id/accept', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  // This test does more sequential round-trips against the real database than any other
  // in the suite (two worker profiles, two offers each creating a conversation, the
  // accept transaction, plus two follow-up assertions), so it needs a longer timeout
  // than the file's default 25s to avoid flaking under normal Neon latency.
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
    // Accepting the offer is the client's yes; the quote starts accepted so no second tap is needed.
    expect(quotes[0].status).toBe('ACCEPTED');

    const messages = await prisma.message.findMany({ where: { quoteId: quotes[0].id } });
    expect(messages).toHaveLength(1);

    // The chat payload carries the job's own title/description so a booking can be prefilled from it.
    const chat = await request(app)
      .get(`/api/conversations/${quotes[0].conversationId}/messages`)
      .set('Authorization', `Bearer ${client.token}`);
    const quoteMessage = chat.body.messages.find((m: { quote?: unknown }) => m.quote);
    expect(quoteMessage.quote.jobPost.title).toBe(validJobPostPayload(categoryId).title);
  }, 120000);

  it('rejects accept by a non-owner client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/accept`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects accepting an already-accepted offer', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });
    await request(app).post(`/api/offers/${offerRes.body.id}/accept`).set('Authorization', `Bearer ${client.token}`);

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/accept`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(409);
  });
});

describe('POST /api/offers/:id/decline', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('declines a single offer without closing the job post', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/decline`)
      .set('Authorization', `Bearer ${client.token}`);

    expect(response.status).toBe(200);
    expect(response.body.status).toBe('DECLINED');

    const jobPost = await prisma.jobPost.findUniqueOrThrow({ where: { id: jobPostRes.body.id } });
    expect(jobPost.status).toBe('ACTIVE');
  });

  it('rejects decline by a non-owner client', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/decline`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });
});

async function acceptedOfferFixture(): Promise<{
  clientToken: string;
  workerToken: string;
  offerId: string;
  jobPostId: string;
}> {
  const categoryId = await getCategoryId('Plumbing');
  const client = await createUserAndToken(clientEmail, 'Jenna Client');
  const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
  const jobPostRes = await request(app)
    .post('/api/job-posts')
    .set('Authorization', `Bearer ${client.token}`)
    .send(validJobPostPayload(categoryId));
  const offerRes = await request(app)
    .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
    .set('Authorization', `Bearer ${worker.token}`)
    .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });
  await request(app).post(`/api/offers/${offerRes.body.id}/accept`).set('Authorization', `Bearer ${client.token}`);

  return { clientToken: client.token, workerToken: worker.token, offerId: offerRes.body.id, jobPostId: jobPostRes.body.id };
}

describe('POST /api/offers/:id/appointment', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('proposes an appointment and posts an appointment-card message', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();

    const response = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(201);
    expect(response.body.status).toBe('PENDING');

    const conversationsRes = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${clientToken}`);
    expect(conversationsRes.body.conversations[0].lastMessage.appointmentRequest.id).toBe(response.body.id);
  }, 120000);

  it('rejects an appointment proposal for an offer that is not yet accepted', async () => {
    const categoryId = await getCategoryId('Plumbing');
    const client = await createUserAndToken(clientEmail, 'Jenna Client');
    const worker = await createEligibleWorkerAndToken(workerEmail, 'Marcus Worker', categoryId);
    const jobPostRes = await request(app)
      .post('/api/job-posts')
      .set('Authorization', `Bearer ${client.token}`)
      .send(validJobPostPayload(categoryId));
    const offerRes = await request(app)
      .post(`/api/job-posts/${jobPostRes.body.id}/offers`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({ price: 95, estimatedMinutes: 45, message: 'Offer' });

    const response = await request(app)
      .post(`/api/offers/${offerRes.body.id}/appointment`)
      .set('Authorization', `Bearer ${worker.token}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(409);
  });

  it('rejects a proposal from a worker who does not own the offer', async () => {
    const { offerId } = await acceptedOfferFixture();
    const categoryId = await getCategoryId('Plumbing');
    const otherWorker = await createEligibleWorkerAndToken(otherClientEmail, 'Daniel Worker', categoryId);

    const response = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${otherWorker.token}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    expect(response.status).toBe(403);
  });
});

describe('POST /api/appointments/:id/confirm', () => {
  afterEach(cleanupJobPostFixtures);
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('confirms an appointment and creates the Booking', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();
    const appointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${appointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.appointmentRequest.status).toBe('CONFIRMED');
    expect(response.body.booking.scheduledAt).toBe('2026-05-26T09:00:00.000Z');
    expect(response.body.booking.address).toBe('142 Market St, San Francisco');
    expect(response.body.booking.finalAmount).toBeNull();
  }, 120000);

  it('stamps the created booking with the jobPostId for traceability', async () => {
    const { clientToken, workerToken, offerId, jobPostId } = await acceptedOfferFixture();
    const appointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${appointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(200);
    expect(response.body.booking.jobPostId).toBe(jobPostId);
  }, 120000);

  it('rejects confirm by a non-owner client', async () => {
    const { workerToken, offerId } = await acceptedOfferFixture();
    const otherClient = await createUserAndToken(otherClientEmail, 'Other Client');
    const appointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${appointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${otherClient.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects confirming twice for the same offer', async () => {
    const { clientToken, workerToken, offerId } = await acceptedOfferFixture();
    const firstAppointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-26T09:00:00.000Z',
        proposedEndTime: '2026-05-26T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });
    await request(app)
      .post(`/api/appointments/${firstAppointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);
    const secondAppointmentRes = await request(app)
      .post(`/api/offers/${offerId}/appointment`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({
        proposedStartTime: '2026-05-27T09:00:00.000Z',
        proposedEndTime: '2026-05-27T11:00:00.000Z',
        proposedAddress: '142 Market St, San Francisco',
      });

    const response = await request(app)
      .post(`/api/appointments/${secondAppointmentRes.body.id}/confirm`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(response.status).toBe(409);
  });
});
