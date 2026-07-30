import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import * as firebaseLib from '../src/lib/firebase';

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
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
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
    await prisma.client.deleteMany({ where: { email: locationEmail } });
    await prisma.worker.deleteMany({ where: { email: locationEmail } });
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

  it('defaults to a null location for a freshly signed-up user when location is omitted', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.location).toBeNull();
  });

  it('saves location to the database when location is passed during POST /api/auth/signup', async () => {
    const signupLocEmail = 'signup-location-test@example.com';
    try {
      const res = await request(app).post('/api/auth/signup').send({
        email: signupLocEmail,
        password: 'supersecret123',
        fullName: 'Signup Location User',
        phone: '+15555550099',
        location: 'Lahore, Pakistan · 54000',
      });

      expect(res.status).toBe(201);
      expect(res.body.user.location).toBe('Lahore, Pakistan · 54000');

      const userInDb = await prisma.client.findUnique({ where: { email: signupLocEmail } });
      expect(userInDb?.location).toBe('Lahore, Pakistan · 54000');
    } finally {
      await prisma.client.deleteMany({ where: { email: signupLocEmail } });
    }
  });

  it('rejects an unauthenticated request', async () => {
    const response = await request(app).patch('/api/users/me').send({ location: 'Somewhere' });

    expect(response.status).toBe(401);
  });
});

describe('PATCH /api/users/me with firebaseIdToken', () => {
  const email = 'social-phone-test@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function createUserAndToken(): Promise<string> {
    const res = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Social Phone Test',
      phone: '+15555550088',
    });
    return res.body.token;
  }

  it('sets phoneVerified to true when the firebaseIdToken matches the submitted phone', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-456',
      phone_number: '+15555550099',
    });

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'valid-token' });

    expect(response.status).toBe(200);
    expect(response.body.phone).toBe('+15555550099');
    expect(response.body.phoneVerified).toBe(true);
  });

  it('rejects when the decoded phone_number does not match the submitted phone, and writes nothing', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-456',
      phone_number: '+19999999999',
    });

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'valid-token' });

    expect(response.status).toBe(401);

    const check = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(check.body.phone).toBe('+15555550088');
    expect(check.body.phoneVerified).toBe(false);
  });

  it('rejects an invalid/expired firebaseIdToken and writes nothing', async () => {
    const token = await createUserAndToken();
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockRejectedValueOnce(new Error('Invalid token'));

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550099', firebaseIdToken: 'bad-token' });

    expect(response.status).toBe(401);
  });

  it('rejects a phone change with no firebaseIdToken and no otpCode', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550077' });

    expect(response.status).toBe(400);

    const check = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(check.body.phone).toBe('+15555550088');
  });

  it('rejects a phone change with an otpCode that was never verified, and writes nothing', async () => {
    const token = await createUserAndToken();

    const response = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ phone: '+15555550077', otpCode: '000000' });

    expect(response.status).toBe(401);

    const check = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(check.body.phone).toBe('+15555550088');
    expect(check.body.phoneVerified).toBe(false);
  });

  it('sets phoneVerified to true when a matching verified otpCode is provided', async () => {
    const token = await createUserAndToken();
    await prisma.otpCode.create({
      data: {
        phone: '+15555550077',
        code: '654321',
        expiresAt: new Date(Date.now() + 5 * 60 * 1000),
        verified: true,
      },
    });

    try {
      const response = await request(app)
        .patch('/api/users/me')
        .set('Authorization', `Bearer ${token}`)
        .send({ phone: '+15555550077', otpCode: '654321' });

      expect(response.status).toBe(200);
      expect(response.body.phone).toBe('+15555550077');
      expect(response.body.phoneVerified).toBe(true);
    } finally {
      await prisma.otpCode.deleteMany({ where: { phone: '+15555550077' } });
    }
  });
});
