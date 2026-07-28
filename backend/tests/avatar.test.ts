import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { uploadBuffer } from '../src/services/cloudinary.service';

jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/demo/avatars/test.jpg'),
}));

const app = createApp();
const mockedUploadBuffer = uploadBuffer as jest.Mock;
const email = 'avatar-test@example.com';

describe('POST /api/users/me/avatar', () => {
  let token: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Avatar Test',
      phone: '+15555550037',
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

  it('uploads an avatar and saves the URL', async () => {
    const response = await request(app)
      .post('/api/users/me/avatar')
      .set('Authorization', `Bearer ${token}`)
      .attach('file', Buffer.from('fake-image-content'), 'avatar.jpg');

    expect(response.status).toBe(200);
    expect(response.body.avatarUrl).toBe('https://res.cloudinary.com/demo/avatars/test.jpg');
  });

  it('rejects requests without a file', async () => {
    const response = await request(app)
      .post('/api/users/me/avatar')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(400);
  });

  it('returns a clean error response instead of hanging when the upload service rejects', async () => {
    mockedUploadBuffer.mockRejectedValueOnce(new Error('Cloudinary is unreachable'));

    const response = await request(app)
      .post('/api/users/me/avatar')
      .set('Authorization', `Bearer ${token}`)
      .attach('file', Buffer.from('fake-image-content'), 'avatar.jpg');

    expect(response.status).toBe(500);
    expect(response.body.error).toBe('Failed to upload avatar');
  });
});
