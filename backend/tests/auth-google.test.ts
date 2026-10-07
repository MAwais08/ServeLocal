import request from 'supertest';

// google-auth-library's OAuth2Client.verifyIdToken talks to Google's live
// signing keys — mock it so this test file can control exactly what payload
// a "Google token" resolves to. `mockVerifyIdToken` is captured by closure;
// the `mock` prefix is required for Jest's hoisting to allow that reference
// inside the (hoisted) jest.mock factory below.
const mockVerifyIdToken = jest.fn();
jest.mock('google-auth-library', () => {
  // firebase-admin's own ApplicationDefaultCredential path imports GoogleAuth
  // from this same package — spread the real module so only OAuth2Client is
  // overridden, instead of replacing every export wholesale.
  const actual = jest.requireActual('google-auth-library');
  return {
    ...actual,
    OAuth2Client: jest.fn().mockImplementation(() => ({
      verifyIdToken: mockVerifyIdToken,
    })),
  };
});

import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('POST /api/auth/google — needsRole', () => {
  const email = 'new-google-user@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
    jest.clearAllMocks();
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns needsRole and creates nothing for a brand-new email with no role', async () => {
    mockVerifyIdToken.mockResolvedValueOnce({
      getPayload: () => ({ email, name: 'New Google User', picture: null }),
    });

    const res = await request(app).post('/api/auth/google').send({ idToken: 'fake-id-token' });

    expect(res.status).toBe(200);
    expect(res.body.needsRole).toBe(true);
    expect(res.body.email).toBe(email);
    expect(res.body.token).toBeUndefined();

    const client = await prisma.client.findUnique({ where: { email } });
    const worker = await prisma.worker.findUnique({ where: { email } });
    expect(client).toBeNull();
    expect(worker).toBeNull();
  });

  it('creates a CLIENT when role is supplied on the same brand-new email', async () => {
    mockVerifyIdToken.mockResolvedValueOnce({
      getPayload: () => ({ email, name: 'New Google User', picture: null }),
    });

    const res = await request(app).post('/api/auth/google').send({ idToken: 'fake-id-token', role: 'CLIENT' });

    expect(res.status).toBe(200);
    expect(res.body.token).toEqual(expect.any(String));
    expect(res.body.user.role).toBe('CLIENT');
  });

  it('signs in directly (no needsRole) for an existing account, even with no role sent', async () => {
    await prisma.client.create({ data: { email, passwordHash: '', fullName: 'Existing Google Client' } });

    mockVerifyIdToken.mockResolvedValueOnce({
      getPayload: () => ({ email, name: 'Existing Google Client', picture: null }),
    });

    const res = await request(app).post('/api/auth/google').send({ idToken: 'fake-id-token' });

    expect(res.status).toBe(200);
    expect(res.body.needsRole).toBeUndefined();
    expect(res.body.token).toEqual(expect.any(String));
  });
});
