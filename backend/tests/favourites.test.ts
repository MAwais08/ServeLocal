import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'fav-client@example.com';
const workerEmail = 'fav-worker@example.com';

async function createClientAndToken(): Promise<string> {
  const res = await request(app).post('/api/auth/signup').send({
    email: clientEmail,
    password: 'supersecret123',
    fullName: 'Fav Client',
    phone: '+15555550044',
  });
  return res.body.token;
}

async function createWorkerUserId(): Promise<string> {
  const signupRes = await request(app).post('/api/auth/signup').send({
    email: workerEmail,
    password: 'supersecret123',
    fullName: 'Fav Worker',
    phone: '+15555550045',
    role: 'WORKER',
  });
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });

  await request(app)
    .post('/api/workers/profile')
    .set('Authorization', `Bearer ${signupRes.body.token}`)
    .send({ categoryId: category.id, trade: 'Master Plumber', visitFee: 75 });

  return signupRes.body.user.id;
}

describe('Favourites', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('adds, lists, and removes a favourite worker', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    const addResponse = await request(app)
      .post('/api/favourites')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId });

    expect(addResponse.status).toBe(201);

    const listResponse = await request(app)
      .get('/api/favourites')
      .set('Authorization', `Bearer ${token}`);

    expect(listResponse.status).toBe(200);
    expect(listResponse.body.favourites.length).toBe(1);

    const deleteResponse = await request(app)
      .delete(`/api/favourites/${workerId}`)
      .set('Authorization', `Bearer ${token}`);

    expect(deleteResponse.status).toBe(204);
  });
});
