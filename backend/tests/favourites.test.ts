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
    await prisma.user.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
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
    expect(listResponse.body.favourites).toHaveLength(1);
    expect(listResponse.body.favourites[0].workerId).toBe(workerId);

    const removeResponse = await request(app)
      .delete(`/api/favourites/${workerId}`)
      .set('Authorization', `Bearer ${token}`);

    expect(removeResponse.status).toBe(204);

    const listAfterRemove = await request(app)
      .get('/api/favourites')
      .set('Authorization', `Bearer ${token}`);

    expect(listAfterRemove.body.favourites).toHaveLength(0);
  });

  it('rejects favouriting the same worker twice with a 409', async () => {
    const token = await createClientAndToken();
    const workerId = await createWorkerUserId();

    await request(app).post('/api/favourites').set('Authorization', `Bearer ${token}`).send({ workerId });

    const response = await request(app)
      .post('/api/favourites')
      .set('Authorization', `Bearer ${token}`)
      .send({ workerId });

    expect(response.status).toBe(409);
  });

  it('removing a favourite that does not exist is idempotent (204)', async () => {
    const token = await createClientAndToken();

    const response = await request(app)
      .delete('/api/favourites/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(204);
  });
});
