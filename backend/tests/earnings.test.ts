import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { validSlot } from './helpers/slot';

const app = createApp();
const workerEmail = 'earnings-worker@example.com';
const clientEmail = 'earnings-client@example.com';

async function cleanup(): Promise<void> {
  await prisma.booking.deleteMany({
    where: { OR: [{ client: { email: clientEmail } }, { worker: { email: workerEmail } }] },
  });
  await prisma.worker.deleteMany({ where: { email: workerEmail } });
  await prisma.client.deleteMany({ where: { email: clientEmail } });
}

async function signupWorker(): Promise<{ token: string; workerId: string }> {
  const category = await prisma.category.findFirstOrThrow({ where: { active: true } });
  const res = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Earnings Test Worker',
    phone: '+15555550090',
    role: 'WORKER',
  });
  const token = res.body.token;
  const workerId = res.body.user.id;
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId: category.id, trade: 'Plumber', visitFee: 60 });
  await request(app).post('/api/subscriptions/mock-trial').set('Authorization', `Bearer ${token}`);
  return { token, workerId };
}

async function signupClient(): Promise<{ token: string }> {
  const res = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Earnings Test Client',
    phone: '+15555550091',
    role: 'CLIENT',
  });
  return { token: res.body.token };
}

async function completedBooking(workerId: string, workerToken: string, clientToken: string, amount: number) {
  const created = await request(app)
    .post('/api/bookings')
    .set('Authorization', `Bearer ${clientToken}`)
    .send({
      workerId,
      scheduledAt: validSlot(),
      address: '142 Market St',
      description: 'Leak repair',
    });

  await request(app)
    .post(`/api/bookings/${created.body.id}/accept`)
    .set('Authorization', `Bearer ${workerToken}`);

  const completed = await request(app)
    .post(`/api/bookings/${created.body.id}/complete`)
    .set('Authorization', `Bearer ${workerToken}`)
    .send({ finalAmount: amount, cashConfirmed: true });

  return completed.body.id as string;
}

describe('GET /api/workers/me/earnings', () => {
  jest.setTimeout(60000);

  let workerToken: string;
  let workerId: string;
  let clientToken: string;

  beforeEach(async () => {
    await cleanup();
    const worker = await signupWorker();
    workerToken = worker.token;
    workerId = worker.workerId;
    clientToken = (await signupClient()).token;
  });

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects requests without a token', async () => {
    const res = await request(app).get('/api/workers/me/earnings');
    expect(res.status).toBe(401);
  });

  it('rejects a client', async () => {
    const res = await request(app).get('/api/workers/me/earnings').set('Authorization', `Bearer ${clientToken}`);
    expect(res.status).toBe(403);
  });

  it('starts at zero for a worker with no completed bookings', async () => {
    const res = await request(app).get('/api/workers/me/earnings').set('Authorization', `Bearer ${workerToken}`);
    expect(res.status).toBe(200);
    expect(res.body.week.totalEarned).toBe(0);
    expect(res.body.week.jobsDone).toBe(0);
    expect(res.body.week.avgPerJob).toBe(0);
    expect(res.body.week.transactions).toEqual([]);
    expect(res.body.month.totalEarned).toBe(0);
    expect(res.body.allTime.totalEarned).toBe(0);
    expect(res.body.allTime.labels).toHaveLength(6);
  });

  it('counts a completed booking toward week, month, and all-time totals', async () => {
    await completedBooking(workerId, workerToken, clientToken, 170);

    const res = await request(app).get('/api/workers/me/earnings').set('Authorization', `Bearer ${workerToken}`);
    expect(res.status).toBe(200);
    expect(res.body.week.totalEarned).toBe(170);
    expect(res.body.week.jobsDone).toBe(1);
    expect(res.body.week.avgPerJob).toBe(170);
    expect(res.body.week.transactions).toHaveLength(1);
    expect(res.body.week.transactions[0].amount).toBe(170);
    expect(res.body.week.transactions[0].title).toContain('Earnings Test Client');

    expect(res.body.month.totalEarned).toBe(170);
    expect(res.body.month.jobsDone).toBe(1);

    expect(res.body.allTime.totalEarned).toBe(170);
    expect(res.body.allTime.jobsDone).toBe(1);
  });

  it('averages correctly across multiple completed bookings', async () => {
    await completedBooking(workerId, workerToken, clientToken, 100);
    await completedBooking(workerId, workerToken, clientToken, 50);

    const res = await request(app).get('/api/workers/me/earnings').set('Authorization', `Bearer ${workerToken}`);
    expect(res.body.week.totalEarned).toBe(150);
    expect(res.body.week.jobsDone).toBe(2);
    expect(res.body.week.avgPerJob).toBe(75);
  });

  it('ignores bookings that are not completed', async () => {
    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: validSlot(),
        address: '142 Market St',
        description: 'Leak repair',
      });
    await request(app).post(`/api/bookings/${created.body.id}/accept`).set('Authorization', `Bearer ${workerToken}`);

    const res = await request(app).get('/api/workers/me/earnings').set('Authorization', `Bearer ${workerToken}`);
    expect(res.body.week.totalEarned).toBe(0);
    expect(res.body.week.jobsDone).toBe(0);
  });
});
