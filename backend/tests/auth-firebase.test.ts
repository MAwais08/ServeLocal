import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import * as firebaseLib from '../src/lib/firebase';

const app = createApp();

jest.setTimeout(60000);

const uid = 'test-firebase-uid-1';
const email = 'firebase-native@example.com';
const phone = '+15555559400';

function mockToken(overrides: Partial<firebaseLib.VerifiedFirebaseToken> = {}) {
  jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValue({
    uid,
    email,
    name: 'Firebase Native',
    ...overrides,
  });
}

async function cleanup() {
  await prisma.client.deleteMany({ where: { OR: [{ firebaseUid: uid }, { email }] } });
  await prisma.worker.deleteMany({ where: { OR: [{ firebaseUid: uid }, { email }] } });
}

describe('Firebase-native auth', () => {
  beforeEach(cleanup);
  afterEach(async () => {
    jest.restoreAllMocks();
    await cleanup();
  });
  afterAll(async () => {
    await prisma.$disconnect();
  });

  describe('POST /api/auth/firebase/login', () => {
    it('rejects an invalid Firebase token', async () => {
      jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockRejectedValue(new Error('bad token'));
      const res = await request(app).post('/api/auth/firebase/login').send({ idToken: 'bad' });
      expect(res.status).toBe(401);
    });

    it('returns needsProfile (and creates nothing) for a Firebase identity with no profile yet', async () => {
      mockToken();
      const res = await request(app).post('/api/auth/firebase/login').send({ idToken: 'valid' });

      expect(res.status).toBe(200);
      expect(res.body.needsProfile).toBe(true);
      expect(res.body.email).toBe(email);
      expect(res.body.token).toBeUndefined();
      expect(await prisma.client.findUnique({ where: { firebaseUid: uid } })).toBeNull();
      expect(await prisma.worker.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('signs an existing profile in by firebaseUid', async () => {
      await prisma.client.create({
        data: { firebaseUid: uid, email, passwordHash: '', fullName: 'Existing Client' },
      });
      mockToken();

      const res = await request(app).post('/api/auth/firebase/login').send({ idToken: 'valid' });

      expect(res.status).toBe(200);
      expect(res.body.token).toEqual(expect.any(String));
      expect(res.body.user.role).toBe('CLIENT');
    });

    it('rejects a suspended account', async () => {
      await prisma.client.create({
        data: { firebaseUid: uid, email, passwordHash: '', fullName: 'Suspended', suspended: true },
      });
      mockToken();

      const res = await request(app).post('/api/auth/firebase/login').send({ idToken: 'valid' });
      expect(res.status).toBe(403);
    });
  });

  describe('POST /api/auth/firebase/complete-profile', () => {
    it('creates a client profile keyed by firebaseUid, then that uid can log in', async () => {
      mockToken();
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT' });

      expect(res.status).toBe(201);
      expect(res.body.token).toEqual(expect.any(String));
      expect(res.body.user.role).toBe('CLIENT');

      const row = await prisma.client.findUnique({ where: { firebaseUid: uid } });
      expect(row?.email).toBe(email);
      expect(row?.phone).toBeNull();
      expect(row?.phoneVerified).toBe(false);

      const login = await request(app).post('/api/auth/firebase/login').send({ idToken: 'valid' });
      expect(login.status).toBe(200);
      expect(login.body.user.id).toBe(row?.id);
    });

    it('takes the phone from the verified token and marks it verified', async () => {
      mockToken({ phone_number: phone });
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT', phone });

      expect(res.status).toBe(201);
      const row = await prisma.client.findUnique({ where: { firebaseUid: uid } });
      expect(row?.phone).toBe(phone);
      expect(row?.phoneVerified).toBe(true);
    });

    it('creates a worker profile when role is WORKER', async () => {
      mockToken();
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'WORKER' });

      expect(res.status).toBe(201);
      expect(res.body.user.role).toBe('WORKER');
      expect(await prisma.worker.findUnique({ where: { firebaseUid: uid } })).not.toBeNull();
      expect(await prisma.client.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('rejects a second profile for the same Firebase identity', async () => {
      mockToken();
      await request(app).post('/api/auth/firebase/complete-profile').send({ idToken: 'valid', role: 'CLIENT' });

      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'WORKER' });

      expect(res.status).toBe(409);
      expect(await prisma.worker.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('rejects when the email already belongs to a legacy account in the other table', async () => {
      const category = await prisma.category.findFirst();
      await prisma.worker.create({
        data: { email, passwordHash: 'legacy', fullName: 'Legacy Worker', categoryId: category!.id, trade: 'Tester', visitFee: 50 },
      });
      mockToken();

      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT' });

      expect(res.status).toBe(409);
      expect(await prisma.client.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('rejects a submitted phone that does not match the verified token phone', async () => {
      mockToken({ phone_number: '+19999999999' });
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT', phone });

      expect(res.status).toBe(401);
      expect(await prisma.client.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('rejects a submitted phone when the token carries no verified phone', async () => {
      mockToken();
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT', phone });

      expect(res.status).toBe(400);
      expect(await prisma.client.findUnique({ where: { firebaseUid: uid } })).toBeNull();
    });

    it('rejects a Firebase identity that has no email', async () => {
      mockToken({ email: undefined, phone_number: phone });
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'valid', role: 'CLIENT' });

      expect(res.status).toBe(400);
    });

    it('rejects an invalid Firebase token', async () => {
      jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockRejectedValue(new Error('bad token'));
      const res = await request(app)
        .post('/api/auth/firebase/complete-profile')
        .send({ idToken: 'bad', role: 'CLIENT' });
      expect(res.status).toBe(401);
    });
  });
});
