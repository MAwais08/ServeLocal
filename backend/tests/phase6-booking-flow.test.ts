import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { signToken } from '../src/utils/jwt';
import bcrypt from 'bcryptjs';

const hashPassword = (p: string) => bcrypt.hash(p, 10);
const app = createApp();

describe('Phase 6: Booking flow fixes', () => {
  const testRunId = Date.now().toString().slice(-6);
  const clientEmail = `p6-client-${testRunId}@example.com`;
  const workerEmail = `p6-worker-${testRunId}@example.com`;

  let clientId: string;
  let clientToken: string;
  let workerId: string;
  let workerToken: string;
  let categoryId: string;
  let gigId: string;

  beforeAll(async () => {
    const passwordHash = await hashPassword('password123');

    let category = await prisma.category.findFirst({ where: { active: true } });
    if (!category) {
      category = await prisma.category.create({
        data: { name: `Cat-${testRunId}`, group: 'Home', icon: 'wrench' },
      });
    }
    categoryId = category.id;

    const client = await prisma.client.create({
      data: {
        email: clientEmail,
        passwordHash,
        fullName: 'Phase 6 Client',
        phone: `+1555${testRunId}1`,
      },
    });
    clientId = client.id;
    clientToken = signToken({ userId: client.id, role: 'CLIENT' });

    const worker = await prisma.worker.create({
      data: {
        email: workerEmail,
        passwordHash,
        fullName: 'Phase 6 Worker',
        phone: `+1555${testRunId}2`,
        categoryId,
        trade: 'Electrician',
        visitFee: 65.0,
        subscriptionStatus: 'ACTIVE',
        timeZone: 'America/New_York',
        vacationMode: false,
        suspended: false,
      },
    });
    workerId = worker.id;
    workerToken = signToken({ userId: worker.id, role: 'WORKER' });

    for (let day = 1; day <= 7; day++) {
      await prisma.workingHours.upsert({
        where: { workerId_weekday: { workerId, weekday: day } },
        create: {
          workerId,
          weekday: day,
          isOpen: day <= 5,
          startTime: day <= 5 ? '09:00' : null,
          endTime: day <= 5 ? '18:00' : null,
        },
        update: {
          isOpen: day <= 5,
          startTime: day <= 5 ? '09:00' : null,
          endTime: day <= 5 ? '18:00' : null,
        },
      });
    }

    const gig = await prisma.gig.create({
      data: {
        workerId,
        categoryId,
        title: 'Fix Breaker',
        description: 'Fixing electrical breakers',
        price: 150.0,
      },
    });
    gigId = gig.id;
  });

  afterAll(async () => {
    await prisma.review.deleteMany({ where: { authorId: clientId } });
    await prisma.workerReview.deleteMany({ where: { workerId } });
    await prisma.booking.deleteMany({ where: { workerId } });
    await prisma.gig.deleteMany({ where: { id: gigId } });
    await prisma.blockedDate.deleteMany({ where: { workerId } });
    await prisma.workingHours.deleteMany({ where: { workerId } });
    await prisma.worker.deleteMany({ where: { id: workerId } });
    await prisma.client.deleteMany({ where: { id: clientId } });
  });

  function getFutureDate(weekOffset: number, dayOfWeek: number, hour = 11): Date {
    const d = new Date();
    const currentDay = d.getDay();
    const daysUntilNextMon = ((8 - currentDay) % 7 || 7);
    d.setDate(d.getDate() + daysUntilNextMon + weekOffset * 7 + (dayOfWeek - 1));
    d.setUTCHours(hour + 4, 0, 0, 0);
    return d;
  }

  test('past time or under 2 hours notice rejected', async () => {
    const soon = new Date(Date.now() + 60 * 60 * 1000).toISOString();
    const res = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: soon,
        address: '100 Main St, New York, NY',
        description: 'Need electrical check',
      });

    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/2 hours notice/i);
  });

  test('vacation rejected', async () => {
    await prisma.worker.update({ where: { id: workerId }, data: { vacationMode: true } });
    const futureDate = getFutureDate(1, 1, 10).toISOString();
    const res = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: futureDate,
        address: '100 Main St, New York, NY',
        description: 'Need electrical check',
      });

    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/vacation/i);
    await prisma.worker.update({ where: { id: workerId }, data: { vacationMode: false } });
  });

  test('blocked date rejected', async () => {
    const targetDate = getFutureDate(1, 2, 10);
    const dateStr = targetDate.toISOString().slice(0, 10);

    await prisma.blockedDate.create({
      data: { workerId, date: new Date(`${dateStr}T00:00:00.000Z`) },
    });

    const res = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: targetDate.toISOString(),
        address: '100 Main St, New York, NY',
        description: 'Need electrical check',
      });

    expect(res.status).toBe(409);
    expect(res.body.error).toMatch(/blocked this date/i);
    await prisma.blockedDate.deleteMany({ where: { workerId } });
  });

  test('outside working hours rejected', async () => {
    const targetDate = getFutureDate(1, 7, 10); // Sunday
    const res = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        scheduledAt: targetDate.toISOString(),
        address: '100 Main St, New York, NY',
        description: 'Need electrical check on Sunday',
      });

    expect([400, 409]).toContain(res.status);
    expect(res.body.error).toMatch(/closed|outside/i);
  });

  test('price comes from the gig and ignores client-sent finalAmount', async () => {
    const validDate = getFutureDate(1, 3, 10).toISOString();
    const res = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({
        workerId,
        gigId,
        scheduledAt: validDate,
        address: '100 Main St, New York, NY',
        description: 'Fix my breaker with gig',
        finalAmount: 10.0,
      });

    expect(res.status).toBe(201);
    expect(res.body.finalAmount).toBe('150');
    expect(res.body.gigId).toBe(gigId);
  });

  test('start transition rejected earlier than 1 hour before scheduled time', async () => {
    const validDate = getFutureDate(1, 4, 10);
    const booking = await prisma.booking.create({
      data: {
        clientId,
        workerId,
        scheduledAt: validDate,
        address: '100 Main St, New York, NY',
        description: 'Early start test',
        status: 'ACCEPTED',
      },
    });

    const res = await request(app)
      .post(`/api/bookings/${booking.id}/start`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.status).toBe(400);
    expect(res.body.error).toMatch(/earlier than 1 hour/i);
  });

  test('start and complete transitions succeed within 1 hour', async () => {
    // Scheduled 30 minutes from now (inside the 1-hour window)
    const scheduledSoon = new Date(Date.now() + 30 * 60 * 1000);
    const booking = await prisma.booking.create({
      data: {
        clientId,
        workerId,
        scheduledAt: scheduledSoon,
        address: '100 Main St, New York, NY',
        description: 'Start and complete test',
        status: 'ACCEPTED',
      },
    });

    const startRes = await request(app)
      .post(`/api/bookings/${booking.id}/start`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(startRes.status).toBe(200);
    expect(startRes.body.status).toBe('IN_PROGRESS');

    const completeRes = await request(app)
      .post(`/api/bookings/${booking.id}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 65.0, cashConfirmed: true });

    expect(completeRes.status).toBe(200);
    expect(completeRes.body.status).toBe('COMPLETED');
  });

  test('cancelledBy set to CLIENT on cancel', async () => {
    const booking = await prisma.booking.create({
      data: {
        clientId,
        workerId,
        scheduledAt: getFutureDate(1, 5, 10),
        address: '100 Main St, New York, NY',
        description: 'Client cancel test',
        status: 'PENDING',
      },
    });

    const res = await request(app)
      .post(`/api/bookings/${booking.id}/cancel`)
      .set('Authorization', `Bearer ${clientToken}`);

    expect(res.status).toBe(200);
    expect(res.body.status).toBe('CANCELLED');
    expect(res.body.cancelledBy).toBe('CLIENT');
  });

  test('cancelledBy set to WORKER on decline', async () => {
    const booking = await prisma.booking.create({
      data: {
        clientId,
        workerId,
        scheduledAt: getFutureDate(1, 5, 12),
        address: '100 Main St, New York, NY',
        description: 'Worker decline test',
        status: 'PENDING',
      },
    });

    const res = await request(app)
      .post(`/api/bookings/${booking.id}/decline`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.status).toBe(200);
    expect(res.body.status).toBe('CANCELLED');
    expect(res.body.cancelledBy).toBe('WORKER');
  });

  test('availability excludes booked slots', async () => {
    const targetDate = getFutureDate(2, 1, 10);
    const dateStr = targetDate.toISOString().slice(0, 10);

    const before = await request(app).get(`/api/workers/${workerId}/availability?date=${dateStr}`);
    expect(before.status).toBe(200);
    expect(before.body.available).toBe(true);
    const initialSlotCount = before.body.slots.length;

    await prisma.booking.create({
      data: {
        clientId,
        workerId,
        scheduledAt: targetDate,
        address: '100 Main St, New York, NY',
        description: 'Booked slot',
        status: 'ACCEPTED',
      },
    });

    const after = await request(app).get(`/api/workers/${workerId}/availability?date=${dateStr}`);
    expect(after.status).toBe(200);
    expect(after.body.slots.length).toBe(initialSlotCount - 1);
  });

  test('availability excludes blocked dates', async () => {
    const targetDate = getFutureDate(2, 2, 10);
    const dateStr = targetDate.toISOString().slice(0, 10);

    await prisma.blockedDate.create({
      data: { workerId, date: new Date(`${dateStr}T00:00:00.000Z`) },
    });

    const res = await request(app).get(`/api/workers/${workerId}/availability?date=${dateStr}`);
    expect(res.status).toBe(200);
    expect(res.body.available).toBe(false);
    expect(res.body.slots).toEqual([]);
  });
});
