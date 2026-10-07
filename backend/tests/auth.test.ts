import request from 'supertest';
import bcrypt from 'bcryptjs';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import * as firebaseLib from '../src/lib/firebase';

const app = createApp();

describe('POST /api/auth/signup', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({
      where: { email: { in: ['signup-test@example.com', 'race-test@example.com', 'signup-dup-phone@example.com'] } },
    });
    await prisma.worker.deleteMany({
      where: { email: { in: ['signup-test@example.com', 'race-test@example.com', 'signup-dup-phone@example.com'] } },
    });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a new user with a phone number and returns a token', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    expect(response.status).toBe(201);
    expect(response.body.token).toEqual(expect.any(String));
    expect(response.body.user.email).toBe('signup-test@example.com');
    expect(response.body.user.phone).toBe('+15555559001');
    expect(response.body.user).not.toHaveProperty('passwordHash');

    const otp = await prisma.otpCode.findFirst({ where: { phone: '+15555559001' } });
    expect(otp).not.toBeNull();

    await prisma.otpCode.deleteMany({ where: { phone: '+15555559001' } });
  });

  it('rejects duplicate emails', async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'anotherpassword',
      fullName: 'Someone Else',
      phone: '+15555559099',
    });

    expect(response.status).toBe(409);
    await prisma.otpCode.deleteMany({ where: { phone: { in: ['+15555559001', '+15555559099'] } } });
  });

  it('rejects duplicate phone numbers', async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
      phone: '+15555559001',
    });

    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-dup-phone@example.com',
      password: 'anotherpassword',
      fullName: 'Someone Else',
      phone: '+15555559001',
    });

    expect(response.status).toBe(409);
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559001' } });
  });

  it('rejects invalid input', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'not-an-email',
      password: '123',
      fullName: '',
      phone: 'not-a-phone',
    });

    expect(response.status).toBe(400);
  });

  it('handles concurrent signup with same email (TOCTOU race)', async () => {
    const signupPayload = {
      email: 'race-test@example.com',
      password: 'supersecret123',
      fullName: 'Race Test User',
      phone: '+15555559098',
    };

    const responses = await Promise.all([
      request(app).post('/api/auth/signup').send(signupPayload),
      request(app).post('/api/auth/signup').send(signupPayload),
    ]);

    const statuses = responses.map(r => r.status).sort();
    expect(statuses).toEqual([201, 409]);

    await prisma.otpCode.deleteMany({ where: { phone: '+15555559098' } });
  });
});

describe('POST /api/auth/check-availability', () => {
  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'existing-avail@example.com',
      password: 'supersecret123',
      fullName: 'Avail Test',
      phone: '+15555559876',
    });
  });

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: 'existing-avail@example.com' } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559876' } });
  });

  it('returns available: true when email and phone do not exist', async () => {
    const res = await request(app).post('/api/auth/check-availability').send({
      email: 'new-unique@example.com',
      phone: '+15555559999',
    });
    expect(res.status).toBe(200);
    expect(res.body.available).toBe(true);
  });

  it('rejects with 409 if email already exists', async () => {
    const res = await request(app).post('/api/auth/check-availability').send({
      email: 'existing-avail@example.com',
    });
    expect(res.status).toBe(409);
    expect(res.body.error).toContain('email already exists');
  });

  it('rejects with 409 if phone already exists', async () => {
    const res = await request(app).post('/api/auth/check-availability').send({
      phone: '+15555559876',
    });
    expect(res.status).toBe(409);
    expect(res.body.error).toContain('phone number already exists');
  });
});

describe('POST /api/auth/login', () => {
  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
      fullName: 'Login Test',
      phone: '+15555559002',
    });
  });

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: 'login-test@example.com' } });
    await prisma.worker.deleteMany({ where: { email: 'login-test@example.com' } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559002' } });
  });

  it('logs in with correct credentials', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(200);
    expect(response.body.token).toEqual(expect.any(String));
  });

  it('rejects incorrect password', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'wrongpassword',
    });

    expect(response.status).toBe(401);
  });

  it('rejects login for a suspended account', async () => {
    await prisma.client.update({ where: { email: 'login-test@example.com' }, data: { suspended: true } });

    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(403);
  });
});

describe('POST /api/auth/signup — cross-table uniqueness', () => {
  const email = 'cross-table-signup@example.com';
  const phone = '+15555559100';
  const workerOnlyEmail = 'cross-table-signup-worker@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [email, workerOnlyEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [email, workerOnlyEmail] } } });
    await prisma.otpCode.deleteMany({ where: { phone: { in: [phone, '+15555559101'] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects a WORKER signup when the email already exists as a CLIENT', async () => {
    const clientRes = await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Cross Table Client', phone, role: 'CLIENT',
    });
    expect(clientRes.status).toBe(201);

    const workerRes = await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Cross Table Worker', phone: '+15555559101', role: 'WORKER',
    });
    expect(workerRes.status).toBe(409);
    expect(workerRes.body.error).toContain('already exists');
  });

  it('rejects a CLIENT signup when the phone already exists as a WORKER', async () => {
    const workerRes = await request(app).post('/api/auth/signup').send({
      email: workerOnlyEmail, password: 'supersecret123', fullName: 'Cross Table Worker 2', phone, role: 'WORKER',
    });
    expect(workerRes.status).toBe(201);

    const clientRes = await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Cross Table Client 2', phone, role: 'CLIENT',
    });
    expect(clientRes.status).toBe(409);
  });
});

describe('POST /api/auth/check-availability — cross-table uniqueness', () => {
  const email = 'cross-table-avail@example.com';
  const phone = '+15555559200';

  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Avail Cross Table', phone, role: 'CLIENT',
    });
  });

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects a WORKER-role check for an email that already exists as a CLIENT', async () => {
    const res = await request(app).post('/api/auth/check-availability').send({ email, role: 'WORKER' });
    expect(res.status).toBe(409);
  });

  it('rejects a WORKER-role check for a phone that already exists as a CLIENT', async () => {
    const res = await request(app).post('/api/auth/check-availability').send({ phone, role: 'WORKER' });
    expect(res.status).toBe(409);
  });
});

describe('POST /api/auth/login — no role, cross-table duplicate', () => {
  const email = 'chooser-test@example.com';
  const sharedPassword = 'supersecret123';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns needsRoleChoice when the same email/password match both a client and a worker row', async () => {
    const passwordHash = await bcrypt.hash(sharedPassword, 10);
    const category = await prisma.category.findFirst();
    await prisma.client.create({ data: { email, passwordHash, fullName: 'Chooser Client' } });
    await prisma.worker.create({
      data: { email, passwordHash, fullName: 'Chooser Worker', categoryId: category!.id, trade: 'Tester', visitFee: 50 },
    });

    const res = await request(app).post('/api/auth/login').send({ email, password: sharedPassword });

    expect(res.status).toBe(200);
    expect(res.body.needsRoleChoice).toBe(true);
    expect(res.body.token).toBeUndefined();
  });

  it('resolves the chooser by re-submitting with an explicit role', async () => {
    const passwordHash = await bcrypt.hash(sharedPassword, 10);
    const category = await prisma.category.findFirst();
    await prisma.client.create({ data: { email, passwordHash, fullName: 'Chooser Client' } });
    await prisma.worker.create({
      data: { email, passwordHash, fullName: 'Chooser Worker', categoryId: category!.id, trade: 'Tester', visitFee: 50 },
    });

    const res = await request(app).post('/api/auth/login').send({ email, password: sharedPassword, role: 'WORKER' });

    expect(res.status).toBe(200);
    expect(res.body.token).toEqual(expect.any(String));
    expect(res.body.user.role).toBe('WORKER');
  });

  it('refuses the legacy password login for an account Firebase already owns', async () => {
    const passwordHash = await bcrypt.hash(sharedPassword, 10);
    await prisma.client.create({
      data: { email, passwordHash, firebaseUid: 'legacy-guard-uid', fullName: 'Firebase Owned' },
    });

    const noRole = await request(app).post('/api/auth/login').send({ email, password: sharedPassword });
    expect(noRole.status).toBe(401);

    const withRole = await request(app).post('/api/auth/login').send({ email, password: sharedPassword, role: 'CLIENT' });
    expect(withRole.status).toBe(401);
  });

  it('signs straight in (no chooser) when only the client password matches', async () => {
    const clientHash = await bcrypt.hash(sharedPassword, 10);
    const workerHash = await bcrypt.hash('a-totally-different-password', 10);
    const category = await prisma.category.findFirst();
    await prisma.client.create({ data: { email, passwordHash: clientHash, fullName: 'Only Client Matches' } });
    await prisma.worker.create({
      data: { email, passwordHash: workerHash, fullName: 'Different Password Worker', categoryId: category!.id, trade: 'Tester', visitFee: 50 },
    });

    const res = await request(app).post('/api/auth/login').send({ email, password: sharedPassword });

    expect(res.status).toBe(200);
    expect(res.body.needsRoleChoice).toBeUndefined();
    expect(res.body.user.role).toBe('CLIENT');
  });
});

describe('POST /api/auth/signup — Firebase phone verification', () => {
  const email = 'firebase-signup@example.com';
  const phone = '+15555559300';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('sets phoneVerified true and skips the redundant OTP send when the firebaseIdToken phone matches', async () => {
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-signup-1',
      phone_number: phone,
    });

    const res = await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Firebase Verified Signup', phone, firebaseIdToken: 'valid-token',
    });

    expect(res.status).toBe(201);

    const user = await prisma.client.findUnique({ where: { email } });
    expect(user?.phoneVerified).toBe(true);

    const otp = await prisma.otpCode.findFirst({ where: { phone } });
    expect(otp).toBeNull();
  });

  it('rejects when the decoded phone does not match the submitted phone, and creates no account', async () => {
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-signup-2',
      phone_number: '+19999999999',
    });

    const res = await request(app).post('/api/auth/signup').send({
      email, password: 'supersecret123', fullName: 'Mismatch Signup', phone, firebaseIdToken: 'valid-token',
    });

    expect(res.status).toBe(401);
    const user = await prisma.client.findUnique({ where: { email } });
    expect(user).toBeNull();
  });
});
