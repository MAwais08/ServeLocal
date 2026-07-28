import request from 'supertest';
import { createApp } from '../src/app';
import * as firebaseLib from '../src/lib/firebase';

const app = createApp();

describe('POST /api/auth/verify-firebase-token', () => {
  it('returns 400 Bad Request if idToken is missing', async () => {
    const res = await request(app)
      .post('/api/auth/verify-firebase-token')
      .send({});
    expect(res.status).toBe(400);
    expect(res.body.error).toBeDefined();
  });

  it('returns 200 and phone number when token is valid', async () => {
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockResolvedValueOnce({
      uid: 'test-uid-123',
      phone_number: '+15555551234',
    });

    const res = await request(app)
      .post('/api/auth/verify-firebase-token')
      .send({ idToken: 'valid-firebase-id-token' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.phone).toBe('+15555551234');
  });

  it('returns 401 Unauthorized when token verification fails', async () => {
    jest.spyOn(firebaseLib, 'verifyFirebaseIdToken').mockRejectedValueOnce(
      new Error('Invalid token')
    );

    const res = await request(app)
      .post('/api/auth/verify-firebase-token')
      .send({ idToken: 'invalid-token' });

    expect(res.status).toBe(401);
    expect(res.body.error).toBe('Invalid or expired Firebase ID token');
  });
});
