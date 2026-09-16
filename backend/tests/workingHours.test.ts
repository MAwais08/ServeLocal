import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const workerEmail = 'hours-worker@example.com';
const clientEmail = 'hours-client@example.com';

async function cleanup(): Promise<void> {
  await prisma.worker.deleteMany({ where: { email: workerEmail } });
  await prisma.client.deleteMany({ where: { email: clientEmail } });
}

async function signupWorker(): Promise<string> {
  const category = await prisma.category.findFirstOrThrow({ where: { active: true } });
  const res = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Hours Test Worker',
    phone: '+15555550090',
    role: 'WORKER',
  });
  const token = res.body.token;
  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${token}`)
    .send({ categoryId: category.id, trade: 'Plumber', visitFee: 60 });
  return token;
}

const fullWeek = (overrides: Partial<Record<number, any>> = {}) =>
  [1, 2, 3, 4, 5, 6, 7].map((weekday) => ({
    weekday,
    isOpen: true,
    startTime: '09:00',
    endTime: '17:00',
    ...(overrides[weekday] || {}),
  }));

describe('Worker working hours (/api/workers/me/working-hours)', () => {
  let token: string;

  beforeEach(async () => {
    await cleanup();
    token = await signupWorker();
  });

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects requests without a token', async () => {
    const res = await request(app).get('/api/workers/me/working-hours');
    expect(res.status).toBe(401);
  });

  it('rejects a client', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Hours Test Client',
      phone: '+15555550091',
      role: 'CLIENT',
    });
    const res = await request(app)
      .get('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${clientSignup.body.token}`);
    expect(res.status).toBe(403);
  });

  it('returns sensible defaults before any hours are ever set', async () => {
    const res = await request(app).get('/api/workers/me/working-hours').set('Authorization', `Bearer ${token}`);
    expect(res.status).toBe(200);
    expect(res.body.hours.length).toBe(7);
    const sunday = res.body.hours.find((h: any) => h.weekday === 7);
    expect(sunday.isOpen).toBe(false);
    const monday = res.body.hours.find((h: any) => h.weekday === 1);
    expect(monday.isOpen).toBe(true);
    expect(monday.startTime).toBe('09:00');
  });

  it('sets a full week and reads it back exactly', async () => {
    const hours = fullWeek({ 7: { isOpen: false, startTime: null, endTime: null } });

    const putRes = await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours });
    expect(putRes.status).toBe(200);

    const getRes = await request(app).get('/api/workers/me/working-hours').set('Authorization', `Bearer ${token}`);
    const tuesday = getRes.body.hours.find((h: any) => h.weekday === 2);
    expect(tuesday.startTime).toBe('09:00');
    expect(tuesday.endTime).toBe('17:00');
    const sunday = getRes.body.hours.find((h: any) => h.weekday === 7);
    expect(sunday.isOpen).toBe(false);
    expect(sunday.startTime).toBeNull();
  });

  it('nulls out start/end time server-side when isOpen is false, even if the client sent times', async () => {
    const hours = fullWeek({ 3: { isOpen: false, startTime: '09:00', endTime: '17:00' } });

    await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours });

    const getRes = await request(app).get('/api/workers/me/working-hours').set('Authorization', `Bearer ${token}`);
    const wednesday = getRes.body.hours.find((h: any) => h.weekday === 3);
    expect(wednesday.isOpen).toBe(false);
    expect(wednesday.startTime).toBeNull();
    expect(wednesday.endTime).toBeNull();
  });

  it('rejects an open day with no start/end time', async () => {
    const hours = fullWeek({ 1: { isOpen: true, startTime: null, endTime: null } });
    const res = await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours });
    expect(res.status).toBe(400);
  });

  it('rejects a malformed time string', async () => {
    const hours = fullWeek({ 1: { startTime: '9am' } });
    const res = await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours });
    expect(res.status).toBe(400);
  });

  it('rejects a duplicate weekday in the same request', async () => {
    const hours = fullWeek();
    hours[6] = { ...hours[0] }; // duplicate weekday 1, missing weekday 7
    const res = await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours });
    expect(res.status).toBe(400);
  });

  it('rejects fewer than 7 days', async () => {
    const res = await request(app)
      .patch('/api/workers/me/working-hours')
      .set('Authorization', `Bearer ${token}`)
      .send({ hours: fullWeek().slice(0, 6) });
    expect(res.status).toBe(400);
  });
});
