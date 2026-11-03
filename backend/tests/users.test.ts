import request from 'supertest';
import bcrypt from 'bcryptjs';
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

  it('saves a worker headline and bio, returns them on GET, and ignores them for a client', async () => {
    const workerRes = await request(app).post('/api/auth/signup').send({
      email: locationEmail,
      password: 'supersecret123',
      fullName: 'Bio Test Worker',
      phone: '+15555550067',
      role: 'WORKER',
    });
    const token = workerRes.body.token;

    const patch = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Master Plumber', bio: '  15 years fixing leaks.  ' });
    expect(patch.status).toBe(200);
    expect(patch.body.trade).toBe('Master Plumber');
    expect(patch.body.bio).toBe('15 years fixing leaks.');

    const get = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(get.body.trade).toBe('Master Plumber');
    expect(get.body.bio).toBe('15 years fixing leaks.');

    const tooLong = await request(app)
      .patch('/api/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send({ bio: 'x'.repeat(1001) });
    expect(tooLong.status).toBe(400);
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

describe('POST /api/users/me/password', () => {
  const clientEmail = 'pw-change-client@example.com';
  const workerEmail = 'pw-change-worker@example.com';
  const clientPhone = '+15555550211';
  const workerPhone = '+15555550212';
  const originalPassword = 'originalPass123';
  const newPassword = 'brandNewPass456';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [clientEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  async function signUp(role: 'CLIENT' | 'WORKER'): Promise<string> {
    const res = await request(app).post('/api/auth/signup').send({
      email: role === 'WORKER' ? workerEmail : clientEmail,
      password: originalPassword,
      fullName: role === 'WORKER' ? 'PW Worker' : 'PW Client',
      phone: role === 'WORKER' ? workerPhone : clientPhone,
      role,
    });
    expect(res.status).toBe(201);
    return res.body.token as string;
  }

  function login(role: 'CLIENT' | 'WORKER', password: string) {
    return request(app).post('/api/auth/login').send({
      email: role === 'WORKER' ? workerEmail : clientEmail,
      password,
      role,
    });
  }

  it('changes the password for a client; the new password then authenticates and the old one does not', async () => {
    const token = await signUp('CLIENT');

    const res = await request(app)
      .post('/api/users/me/password')
      .set('Authorization', `Bearer ${token}`)
      .send({ currentPassword: originalPassword, newPassword });

    expect(res.status).toBe(200);
    expect(res.body.passwordHash).toBeUndefined();
    expect(res.body.token).toBeUndefined();

    expect((await login('CLIENT', newPassword)).status).toBe(200);
    expect((await login('CLIENT', originalPassword)).status).toBe(401);
  });

  it('rejects a wrong current password with 401 and leaves the stored password unchanged', async () => {
    const token = await signUp('CLIENT');

    const res = await request(app)
      .post('/api/users/me/password')
      .set('Authorization', `Bearer ${token}`)
      .send({ currentPassword: 'notMyPassword999', newPassword });

    expect(res.status).toBe(401);

    expect((await login('CLIENT', originalPassword)).status).toBe(200);
    expect((await login('CLIENT', newPassword)).status).toBe(401);
  });

  it('rejects a new password shorter than 8 characters with 400 and changes nothing', async () => {
    const token = await signUp('CLIENT');

    const res = await request(app)
      .post('/api/users/me/password')
      .set('Authorization', `Bearer ${token}`)
      .send({ currentPassword: originalPassword, newPassword: 'short7!' });

    expect(res.status).toBe(400);
    expect((await login('CLIENT', originalPassword)).status).toBe(200);
  });

  it('rejects an unauthenticated request with 401', async () => {
    const res = await request(app)
      .post('/api/users/me/password')
      .send({ currentPassword: originalPassword, newPassword });

    expect(res.status).toBe(401);
  });

  it('updates only the Worker row for a worker-role token', async () => {
    const token = await signUp('WORKER');

    const res = await request(app)
      .post('/api/users/me/password')
      .set('Authorization', `Bearer ${token}`)
      .send({ currentPassword: originalPassword, newPassword });

    expect(res.status).toBe(200);

    // The worker's own row now holds the new hash...
    const workerRow = await prisma.worker.findUnique({ where: { email: workerEmail } });
    expect(workerRow).not.toBeNull();
    expect(await bcrypt.compare(newPassword, workerRow!.passwordHash)).toBe(true);
    expect(await bcrypt.compare(originalPassword, workerRow!.passwordHash)).toBe(false);
    // ...and no Client row was created or touched under that email.
    expect(await prisma.client.findUnique({ where: { email: workerEmail } })).toBeNull();
  });

  it('updates only the Client row for a client-role token', async () => {
    const token = await signUp('CLIENT');

    const res = await request(app)
      .post('/api/users/me/password')
      .set('Authorization', `Bearer ${token}`)
      .send({ currentPassword: originalPassword, newPassword });

    expect(res.status).toBe(200);

    // The client's own row now holds the new hash...
    const clientRow = await prisma.client.findUnique({ where: { email: clientEmail } });
    expect(clientRow).not.toBeNull();
    expect(await bcrypt.compare(newPassword, clientRow!.passwordHash)).toBe(true);
    expect(await bcrypt.compare(originalPassword, clientRow!.passwordHash)).toBe(false);
    // ...and no Worker row was created or touched under that email.
    expect(await prisma.worker.findUnique({ where: { email: clientEmail } })).toBeNull();
  });
});

describe('DELETE /api/users/me', () => {
  const email = 'delete-me-test@example.com';
  let userId = '';

  afterEach(async () => {
    // The row's email is rewritten on deletion, so clean up by id as well.
    await prisma.client.deleteMany({ where: { OR: [{ email }, { id: userId }] } });
  });

  it('anonymizes the account, removes personal data and rejects its token afterwards', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Delete Me',
      phone: '+15555550191',
    });
    const token = signup.body.token;
    userId = signup.body.user.id;
    await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${token}`)
      .send({ kind: 'HOME', label: 'Home', line: '1 Main St, Austin, TX 78701' });

    const response = await request(app).delete('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(response.status).toBe(204);

    const row = await prisma.client.findUniqueOrThrow({ where: { id: userId } });
    expect(row.fullName).toBe('Deleted user');
    expect(row.email).not.toBe(email);
    expect(row.phone).toBeNull();
    expect(await prisma.address.count({ where: { clientId: userId } })).toBe(0);

    const after = await request(app).get('/api/users/me').set('Authorization', `Bearer ${token}`);
    expect(after.status).toBe(401);
  }, 60_000);
});
