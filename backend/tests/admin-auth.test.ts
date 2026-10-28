import request from 'supertest';
import bcrypt from 'bcryptjs';
import { authenticator } from 'otplib';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const email = 'admin-auth-test@example.com';
const password = 'a-long-test-password';
const secret = authenticator.generateSecret();

beforeEach(async () => {
  await prisma.admin.deleteMany({ where: { email } });
  await prisma.admin.create({ data: { email, passwordHash: await bcrypt.hash(password, 4), totpSecret: secret } });
});

afterAll(async () => {
  await prisma.admin.deleteMany({ where: { email } });
  await prisma.$disconnect();
});

describe('admin login', () => {
  it('password then 2FA code yields an ADMIN token that opens admin routes', async () => {
    const step = await request(app).post('/api/admin/auth/login').send({ email, password });
    expect(step.status).toBe(200);

    const done = await request(app)
      .post('/api/admin/auth/verify-2fa')
      .send({ stepToken: step.body.stepToken, code: authenticator.generate(secret) });
    expect(done.status).toBe(200);

    const list = await request(app).get('/api/admin/categories').set('Authorization', `Bearer ${done.body.token}`);
    expect(list.status).toBe(200);
  });

  it('rejects a wrong password with the same message as an unknown email', async () => {
    const wrong = await request(app).post('/api/admin/auth/login').send({ email, password: 'nope' });
    const unknown = await request(app).post('/api/admin/auth/login').send({ email: 'nobody@example.com', password });
    expect(wrong.status).toBe(401);
    expect(unknown.body.error).toBe(wrong.body.error);
  });

  it('rejects a wrong 2FA code, and the step token is useless as a session token', async () => {
    const step = await request(app).post('/api/admin/auth/login').send({ email, password });
    const bad = await request(app)
      .post('/api/admin/auth/verify-2fa')
      .send({ stepToken: step.body.stepToken, code: '000000' });
    expect(bad.status).toBe(401);

    const probe = await request(app).get('/api/admin/categories').set('Authorization', `Bearer ${step.body.stepToken}`);
    expect(probe.status).toBe(401);
  });

  it('locks the account after 5 wrong passwords', async () => {
    for (let i = 0; i < 5; i++) {
      await request(app).post('/api/admin/auth/login').send({ email, password: 'wrong' });
    }
    const locked = await request(app).post('/api/admin/auth/login').send({ email, password });
    expect(locked.status).toBe(429);
  });

  it('revokes access immediately when the admin is deactivated', async () => {
    const step = await request(app).post('/api/admin/auth/login').send({ email, password });
    const done = await request(app)
      .post('/api/admin/auth/verify-2fa')
      .send({ stepToken: step.body.stepToken, code: authenticator.generate(secret) });
    await prisma.admin.update({ where: { email }, data: { active: false } });

    const list = await request(app).get('/api/admin/categories').set('Authorization', `Bearer ${done.body.token}`);
    // requireAuth rejects a deactivated admin before the admin check is reached.
    expect(list.status).toBe(401);
  });
});
