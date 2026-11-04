import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { validSlot } from './helpers/slot';

const app = createApp();
const clientEmail = 'notif-client@example.com';
const workerEmail = 'notif-worker@example.com';

async function cleanup(): Promise<void> {
  const accounts = [
    ...(await prisma.client.findMany({ where: { email: clientEmail }, select: { id: true } })),
    ...(await prisma.worker.findMany({ where: { email: workerEmail }, select: { id: true } })),
  ];
  const ids = accounts.map((a) => a.id);
  await prisma.notification.deleteMany({ where: { userId: { in: ids } } });
  await prisma.deviceToken.deleteMany({ where: { userId: { in: ids } } });
  await prisma.booking.deleteMany({ where: { OR: [{ client: { email: clientEmail } }, { worker: { email: workerEmail } }] } });
  await prisma.client.deleteMany({ where: { email: clientEmail } });
  await prisma.worker.deleteMany({ where: { email: workerEmail } });
}

describe('Notifications', () => {
  beforeEach(cleanup);
  afterAll(async () => {
    await cleanup();
    await prisma.$disconnect();
  });

  it('feeds booking events to the other party, tracks unread, and registers devices', async () => {
    const clientSignup = await request(app)
      .post('/api/auth/signup')
      .send({ email: clientEmail, password: 'supersecret123', fullName: 'Notif Client', phone: '+15555550181', role: 'CLIENT' });
    const workerSignup = await request(app)
      .post('/api/auth/signup')
      .send({ email: workerEmail, password: 'supersecret123', fullName: 'Notif Worker', phone: '+15555550182', role: 'WORKER' });
    const clientToken = clientSignup.body.token;
    const workerToken = workerSignup.body.token;
    const workerId = workerSignup.body.user.id;

    const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ categoryId: category.id, trade: 'Plumber', visitFee: 60 });
    await prisma.worker.update({ where: { id: workerId }, data: { subscriptionStatus: 'ACTIVE' } });

    await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ workerId, scheduledAt: validSlot(), address: '1 Main St, Austin, TX', description: 'Leaky tap' });

    // notify() is fire-and-forget; give the insert a moment.
    await new Promise((resolve) => setTimeout(resolve, 3000));

    const feed = await request(app).get('/api/notifications').set('Authorization', `Bearer ${workerToken}`);
    expect(feed.status).toBe(200);
    expect(feed.body.unreadCount).toBe(1);
    expect(feed.body.notifications[0].type).toBe('booking_requested');
    expect(feed.body.notifications[0].data.bookingId).toBeTruthy();

    // The client is not told about their own request.
    const clientFeed = await request(app).get('/api/notifications').set('Authorization', `Bearer ${clientToken}`);
    expect(clientFeed.body.notifications).toHaveLength(0);

    // Another user cannot mark it read; the owner can.
    const id = feed.body.notifications[0].id;
    await request(app).post(`/api/notifications/${id}/read`).set('Authorization', `Bearer ${clientToken}`).expect(204);
    expect((await request(app).get('/api/notifications').set('Authorization', `Bearer ${workerToken}`)).body.unreadCount).toBe(1);
    await request(app).post(`/api/notifications/${id}/read`).set('Authorization', `Bearer ${workerToken}`).expect(204);
    expect((await request(app).get('/api/notifications').set('Authorization', `Bearer ${workerToken}`)).body.unreadCount).toBe(0);

    // Device registration is idempotent and validates input.
    const token = 'fcm-test-token-1234567890';
    await request(app).post('/api/devices').set('Authorization', `Bearer ${workerToken}`).send({ token, platform: 'android' }).expect(204);
    await request(app).post('/api/devices').set('Authorization', `Bearer ${workerToken}`).send({ token, platform: 'android' }).expect(204);
    expect(await prisma.deviceToken.count({ where: { token } })).toBe(1);
    await request(app).post('/api/devices').set('Authorization', `Bearer ${workerToken}`).send({ token: 'x', platform: 'android' }).expect(400);
    await request(app).delete('/api/devices').set('Authorization', `Bearer ${workerToken}`).send({ token }).expect(204);
    expect(await prisma.deviceToken.count({ where: { token } })).toBe(0);
  }, 120_000);
});
