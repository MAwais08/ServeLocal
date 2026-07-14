import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('GET /api/users/me', () => {
  const email = 'me-test@example.com';
  let token: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Me Test',
    phone: '+15555550066',
  });
    token = signupResponse.body.token;
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns the authenticated user profile', async () => {
    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.email).toBe(email);
  });

  it('rejects requests without a token', async () => {
    const response = await request(app).get('/api/users/me');
    expect(response.status).toBe(401);
  });

  it('rejects requests with an invalid token', async () => {
    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', 'Bearer not-a-real-token');

    expect(response.status).toBe(401);
  });
});

describe('PATCH /api/users/me', () => {
  const locationEmail = 'location-test@example.com';

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: locationEmail } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function createUserAndToken(): Promise<string> {
    const res = await request(app).post('/api/auth/signup').send({
      email: locationEmail,
      password: 'supersecret123',
      fullName: 'Location Test User',
    phone: '+15555550067',
  });
    return res.body.token;
  }

  it('updates the location for the authenticated user', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: 'San Francisco, CA · 94105' });

    expect(response.status).toBe(200);
    expect(response.body.location).toBe('San Francisco, CA · 94105');
  });

  it('reflects the updated location on GET /api/users/me', async () => {
    const token = await createUserAndToken();

    await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: 'Austin, TX · 78701' });

    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.location).toBe('Austin, TX · 78701');
  });

  it('defaults to a null location for a freshly signed-up user', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.location).toBeNull();
  });

  it('rejects an empty location string', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ location: '   ' });

    expect(response.status).toBe(400);
  });

  it('rejects an unauthenticated request', async () => {
    const response = await request(app).patch('/api/users/me').send({ location: 'Somewhere' });

    expect(response.status).toBe(401);
  });
});
