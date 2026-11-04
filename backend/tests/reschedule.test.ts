import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { signToken } from '../src/utils/jwt';
import { validSlot } from './helpers/slot';

const app = createApp();
const clientEmail = 'resched-client@example.com';
const workerEmail = 'resched-worker@example.com';

async function setupUsers() {
  let client = await prisma.client.findUnique({ where: { email: clientEmail } });
  if (!client) {
    client = await prisma.client.create({
      data: {
        email: clientEmail,
        passwordHash: 'hashed123',
        fullName: 'Resched Client',
        phone: '+15555557701',
      },
    });
  }
  const clientToken = signToken({ userId: client.id, role: 'CLIENT' });

  let category = await prisma.category.findFirst();
  if (!category) {
    category = await prisma.category.create({
      data: { name: 'Resched Test Plumbing', group: 'Home', icon: 'wrench', sortOrder: 1 },
    });
  }

  let worker = await prisma.worker.findUnique({ where: { email: workerEmail } });
  if (!worker) {
    worker = await prisma.worker.create({
      data: {
        email: workerEmail,
        passwordHash: 'hashed123',
        fullName: 'Resched Worker',
        phone: '+15555557702',
        categoryId: category.id,
        trade: 'Plumber',
        visitFee: 75,
        subscriptionStatus: 'ACTIVE',
      },
    });
  }
  const workerToken = signToken({ userId: worker.id, role: 'WORKER' });

  return { client, clientToken, worker, workerToken };
}

describe('Reschedule Booking Flow', () => {
  afterEach(async () => {
    await prisma.booking.deleteMany({
      where: {
        OR: [{ client: { email: clientEmail } }, { worker: { email: workerEmail } }],
      },
    });
    await prisma.worker.deleteMany({ where: { email: workerEmail } });
    await prisma.client.deleteMany({ where: { email: clientEmail } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('allows worker to propose a new time on a PENDING booking, and client to accept', async () => {
    const { client, clientToken, worker, workerToken } = await setupUsers();

    const booking = await prisma.booking.create({
      data: {
        clientId: client.id,
        workerId: worker.id,
        scheduledAt: new Date('2026-06-01T10:00:00.000Z'),
        address: '100 Main St',
        description: 'Fix sink',
        finalAmount: 100,
        status: 'PENDING',
      },
    });

    const newTime = validSlot();
    const resReschedule = await request(app)
      .post(`/api/bookings/${booking.id}/reschedule`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ proposedAt: newTime });

    expect(resReschedule.status).toBe(200);
    expect(resReschedule.body.proposedAt).toBeDefined();

    const resAccept = await request(app)
      .post(`/api/bookings/${booking.id}/accept-reschedule`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(resAccept.status).toBe(200);
    expect(resAccept.body.status).toBe('ACCEPTED');
    expect(resAccept.body.proposedAt).toBeNull();
    expect(new Date(resAccept.body.scheduledAt).toISOString()).toBe(newTime);
  });

  it('rejects reschedule proposal from non-assigned worker', async () => {
    // A real account that isn't the booking's worker — a token for a nonexistent
    // user is now rejected earlier, by requireAuth.
    const { client, worker, clientToken: otherToken } = await setupUsers();

    const booking = await prisma.booking.create({
      data: {
        clientId: client.id,
        workerId: worker.id,
        scheduledAt: new Date('2026-06-01T10:00:00.000Z'),
        address: '100 Main St',
        description: 'Fix sink',
        status: 'PENDING',
      },
    });

    const res = await request(app)
      .post(`/api/bookings/${booking.id}/reschedule`)
      .set('Authorization', `Bearer ${otherToken}`)
      .send({ proposedAt: validSlot() });

    expect(res.status).toBe(403);
  });

  it('rejects reschedule proposal on already ACCEPTED booking', async () => {
    const { client, worker, workerToken } = await setupUsers();

    const booking = await prisma.booking.create({
      data: {
        clientId: client.id,
        workerId: worker.id,
        scheduledAt: new Date('2026-06-01T10:00:00.000Z'),
        address: '100 Main St',
        description: 'Fix sink',
        status: 'ACCEPTED',
      },
    });

    const res = await request(app)
      .post(`/api/bookings/${booking.id}/reschedule`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ proposedAt: validSlot() });

    expect(res.status).toBe(409);
  });
});
