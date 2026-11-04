import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

// Several tests here hash passwords (bcrypt); under the full serial run they can pass 25 s.
jest.setTimeout(60000);

describe('POST /api/auth/password-reset/request', () => {
  const email = 'reset-request-test@example.com';

  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Reset Test',
      phone: '+15555559010',
    });
  });

  afterEach(async () => {
    await prisma.passwordResetCode.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559010' } });
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a reset code for an existing email and returns 200', async () => {
    const response = await request(app).post('/api/auth/password-reset/request').send({ email });

    expect(response.status).toBe(200);

    const reset = await prisma.passwordResetCode.findFirst({ where: { email } });
    expect(reset).not.toBeNull();
    expect(reset?.code).toHaveLength(6);
    expect(reset?.used).toBe(false);
  });

  it('returns 200 even when the email does not exist, without creating a code', async () => {
    const response = await request(app)
      .post('/api/auth/password-reset/request')
      .send({ email: 'no-such-account@example.com' });

    expect(response.status).toBe(200);

    const reset = await prisma.passwordResetCode.findFirst({ where: { email: 'no-such-account@example.com' } });
    expect(reset).toBeNull();
  });

  it('rejects an invalid email format', async () => {
    const response = await request(app).post('/api/auth/password-reset/request').send({ email: 'not-an-email' });
    expect(response.status).toBe(400);
  });
});

describe('POST /api/auth/password-reset/confirm', () => {
  const email = 'reset-confirm-test@example.com';

  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email,
      password: 'originalpassword',
      fullName: 'Reset Confirm Test',
      phone: '+15555559011',
    });
  });

  afterEach(async () => {
    await prisma.passwordResetCode.deleteMany({ where: { email } });
    await prisma.otpCode.deleteMany({ where: { phone: '+15555559011' } });
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  it('resets the password with a valid code and allows login with the new password', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });

    const confirmResponse = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'brandnewpassword123' });

    expect(confirmResponse.status).toBe(200);

    const loginResponse = await request(app)
      .post('/api/auth/login')
      .send({ email, password: 'brandnewpassword123' });

    expect(loginResponse.status).toBe(200);
  });

  it('rejects an incorrect code', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });

    const response = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: '000000', newPassword: 'brandnewpassword123' });

    expect(response.status).toBe(400);
  });

  it('rejects a code that has already been used', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });

    await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'firstnewpassword123' });

    const secondAttempt = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'secondnewpassword123' });

    expect(secondAttempt.status).toBe(400);
  });

  it('rejects an expired code', async () => {
    await request(app).post('/api/auth/password-reset/request').send({ email });
    const reset = await prisma.passwordResetCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });
    await prisma.passwordResetCode.update({ where: { id: reset!.id }, data: { expiresAt: new Date(Date.now() - 1000) } });

    const response = await request(app)
      .post('/api/auth/password-reset/confirm')
      .send({ email, code: reset!.code, newPassword: 'brandnewpassword123' });

    expect(response.status).toBe(400);
  });
});
