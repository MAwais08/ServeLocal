import { verifyFirebaseIdToken } from '../src/lib/firebase';

describe('Firebase Service', () => {
  it('rejects invalid or malformed tokens safely', async () => {
    await expect(verifyFirebaseIdToken('invalid_token')).rejects.toThrow();
  });
});
