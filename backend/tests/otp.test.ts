import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const phone = '+15555550123';

describe('POST /api/auth/otp/send', () => {
  afterEach(async () => {
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates an OTP record for the phone number', async () => {
    const response = await request(app).post('/api/auth/otp/send').send({ phone });

    expect(response.status).toBe(200);

    const otp = await prisma.otpCode.findFirst({ where: { phone } });
    expect(otp).not.toBeNull();
    expect(otp?.code).toHaveLength(6);
  });

  it('rejects an invalid phone number', async () => {
    const response = await request(app).post('/api/auth/otp/send').send({ phone: '123' });
    expect(response.status).toBe(400);
  });
});

describe('POST /api/auth/otp/verify', () => {
  afterEach(async () => {
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  it('verifies a correct code', async () => {
    await request(app).post('/api/auth/otp/send').send({ phone });
    const otp = await prisma.otpCode.findFirst({ where: { phone }, orderBy: { createdAt: 'desc' } });

    const response = await request(app)
      .post('/api/auth/otp/verify')
      .send({ phone, code: otp!.code });

    expect(response.status).toBe(200);
  });

  it('rejects an incorrect code', async () => {
    await request(app).post('/api/auth/otp/send').send({ phone });

    const response = await request(app)
      .post('/api/auth/otp/verify')
      .send({ phone, code: '000000' });

    expect(response.status).toBe(400);
  });
});
