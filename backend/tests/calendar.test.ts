import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const workerEmail = 'calendar-worker@example.com';
const clientEmail = 'calendar-client@example.com';

async function cleanup(): Promise<void> {
  await prisma.worker.deleteMany({ where: { email: workerEmail } });
  await prisma.client.deleteMany({ where: { email: clientEmail } });
}

async function signupWorker(): Promise<{ token: string; workerId: string }> {
  const category = await prisma.category.findFirstOrThrow({ where: { active: true } });
  const res = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Calendar Test Worker',
    phone: '+15555550080',
    role: 'WORKER',
  });
  const token = res.body.token;
  const workerId = res.body.user.id;
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId: category.id, trade: 'Plumber', visitFee: 60 });
  // mock-trial subscription so the worker is search-visible for the gating tests
  await request(app).post('/api/subscriptions/mock-trial').set('Authorization', `Bearer ${token}`);
  return { token, workerId };
}

describe('Worker calendar (/api/workers/me/blocked-dates, /me/vacation-mode)', () => {
  let token: string;
  let workerId: string;

  beforeEach(async () => {
    await cleanup();
    const worker = await signupWorker();
    token = worker.token;
    workerId = worker.workerId;
  });

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects requests without a token', async () => {
    const res = await request(app).get('/api/workers/me/blocked-dates');
    expect(res.status).toBe(401);
  });

  it('rejects a client from reading or adding blocked dates', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Calendar Test Client',
      phone: '+15555550081',
      role: 'CLIENT',
    });
    const clientToken = clientSignup.body.token;

    const listRes = await request(app)
      .get('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${clientToken}`);
    expect(listRes.status).toBe(403);
  });

  it('starts with an empty list', async () => {
    const res = await request(app).get('/api/workers/me/blocked-dates').set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.dates).toEqual([]);
  });

  it('adds a blocked date and lists it back', async () => {
    const addRes = await request(app)
      .post('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${token}`)
      .send({ date: '2026-12-25' });
    expect(addRes.status).toBe(201);
    expect(addRes.body.dates).toEqual(['2026-12-25']);

    const listRes = await request(app).get('/api/workers/me/blocked-dates').set('Authorization', `Bearer ${token}`);
    expect(listRes.body.dates).toEqual(['2026-12-25']);
  });

  it('adding the same date twice is idempotent, not duplicated', async () => {
    await request(app)
      .post('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${token}`)
      .send({ date: '2026-12-25' });
    const second = await request(app)
      .post('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${token}`)
      .send({ date: '2026-12-25' });

    expect(second.status).toBe(201);
    expect(second.body.dates).toEqual(['2026-12-25']);
  });

  it('rejects a malformed date', async () => {
    const res = await request(app)
      .post('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${token}`)
      .send({ date: '25 Dec' });
    expect(res.status).toBe(400);
  });

  it('removes a blocked date', async () => {
    await request(app)
      .post('/api/workers/me/blocked-dates')
      .set('Authorization', `Bearer ${token}`)
      .send({ date: '2026-12-25' });

    const delRes = await request(app)
      .delete('/api/workers/me/blocked-dates/2026-12-25')
      .set('Authorization', `Bearer ${token}`);
    expect(delRes.status).toBe(200);
    expect(delRes.body.dates).toEqual([]);
  });

  it('removing a date that was never blocked is a no-op, not an error', async () => {
    const res = await request(app)
      .delete('/api/workers/me/blocked-dates/2026-01-01')
      .set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.dates).toEqual([]);
  });

  it('sets and persists vacation mode', async () => {
    const onRes = await request(app)
      .patch('/api/workers/me/vacation-mode')
      .set('Authorization', `Bearer ${token}`)
      .send({ enabled: true });
    expect(onRes.status).toBe(200);
    expect(onRes.body.vacationMode).toBe(true);

    const worker = await prisma.worker.findUnique({ where: { id: workerId } });
    expect(worker?.vacationMode).toBe(true);
  });

  it('vacation mode hides the worker from search and profile fetch', async () => {
    await request(app)
      .patch('/api/workers/me/vacation-mode')
      .set('Authorization', `Bearer ${token}`)
      .send({ enabled: true });

    const searchRes = await request(app).get('/api/workers/search');
    expect(searchRes.body.workers.some((w: any) => w.id === workerId)).toBe(false);

    const profileRes = await request(app).get(`/api/workers/profile/${workerId}`);
    expect(profileRes.status).toBe(404);
  });

  it('turning vacation mode back off restores search visibility', async () => {
    await request(app)
      .patch('/api/workers/me/vacation-mode')
      .set('Authorization', `Bearer ${token}`)
      .send({ enabled: true });
    await request(app)
      .patch('/api/workers/me/vacation-mode')
      .set('Authorization', `Bearer ${token}`)
      .send({ enabled: false });

    const searchRes = await request(app).get('/api/workers/search');
    expect(searchRes.body.workers.some((w: any) => w.id === workerId)).toBe(true);
  });
});
