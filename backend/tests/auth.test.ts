import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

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
