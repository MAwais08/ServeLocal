import request from 'supertest';
import bcrypt from 'bcryptjs';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { signToken } from '../src/utils/jwt';
import { FALLBACK_WORKING_HOURS, resolveTimeZone, zoneOffsetMinutes, zonedWallToUtc } from '../src/services/booking-validation.service';

describe('zone helpers', () => {
  test('wall clock in a zone converts to the right UTC instant, across DST', () => {
    // CDT (UTC-5) in October, CST (UTC-6) after the November change.
    expect(zonedWallToUtc('2026-10-27', '09:00', 'America/Chicago').toISOString()).toBe('2026-10-27T14:00:00.000Z');
    expect(zonedWallToUtc('2026-12-01', '09:00', 'America/Chicago').toISOString()).toBe('2026-12-01T15:00:00.000Z');
    expect(zonedWallToUtc('2026-11-01', '12:00', 'America/Chicago').toISOString()).toBe('2026-11-01T18:00:00.000Z');
    expect(zonedWallToUtc('2026-10-27', '09:00', 'America/New_York').toISOString()).toBe('2026-10-27T13:00:00.000Z');
  });

  test('offset and fallback', () => {
    expect(zoneOffsetMinutes(new Date('2026-10-27T14:00:00.000Z'), 'America/Chicago')).toBe(-300);
    expect(zoneOffsetMinutes(new Date('2026-12-01T15:00:00.000Z'), 'America/Chicago')).toBe(-360);
    expect(resolveTimeZone(null)).toBe('America/Chicago');
    expect(resolveTimeZone('Not/AZone')).toBe('America/Chicago');
    expect(resolveTimeZone('America/Denver')).toBe('America/Denver');
  });
});

describe('default working hours', () => {
  test('Saturday is open 10-16 and Sunday is closed, matching what the calendar screen shows', () => {
    expect(FALLBACK_WORKING_HOURS.find((h) => h.weekday === 6)).toEqual({ weekday: 6, isOpen: true, startTime: '10:00', endTime: '16:00' });
    expect(FALLBACK_WORKING_HOURS.find((h) => h.weekday === 7)?.isOpen).toBe(false);
  });
});

describe('booking time for a worker with no time zone set', () => {
  const app = createApp();
  const run = Date.now().toString().slice(-6);
  let clientId = '';
  let workerId = '';
  let clientToken = '';

  beforeAll(async () => {
    const passwordHash = await bcrypt.hash('password123', 10);
    const category = await prisma.category.findFirstOrThrow({ where: { active: true } });
    const client = await prisma.client.create({
      data: { email: `tz-client-${run}@example.com`, passwordHash, fullName: 'TZ Client', phone: `+1556${run}1` },
    });
    const worker = await prisma.worker.create({
      data: {
        email: `tz-worker-${run}@example.com`,
        passwordHash,
        fullName: 'TZ Worker',
        phone: `+1556${run}2`,
        categoryId: category.id,
        trade: 'Plumber',
        visitFee: 60,
        subscriptionStatus: 'ACTIVE',
        // timeZone deliberately left unset, like every worker registered before it was captured
      },
    });
    clientId = client.id;
    workerId = worker.id;
    clientToken = signToken({ userId: client.id, role: 'CLIENT' });
    for (let weekday = 1; weekday <= 7; weekday++) {
      await prisma.workingHours.create({
        data: { workerId, weekday, isOpen: true, startTime: '09:00', endTime: '18:00' },
      });
    }
  }, 60_000);

  afterAll(async () => {
    await prisma.booking.deleteMany({ where: { workerId } });
    await prisma.workingHours.deleteMany({ where: { workerId } });
    await prisma.worker.deleteMany({ where: { id: workerId } });
    await prisma.client.deleteMany({ where: { id: clientId } });
  });

  const book = (scheduledAt: Date) =>
    request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ workerId, scheduledAt: scheduledAt.toISOString(), address: '1 Main St, Austin, TX', description: 'TZ check' });

  const dateOut = (days: number) => new Date(Date.now() + days * 864e5).toISOString().slice(0, 10);

  test('the workday is read in US Central, and closing time itself is not bookable', async () => {
    const day = dateOut(5);
    const afternoon = await book(zonedWallToUtc(day, '14:00', 'America/Chicago')); // 2 PM Central
    expect(afternoon.status).toBe(201);

    const closing = await book(zonedWallToUtc(day, '18:00', 'America/Chicago')); // exactly closing
    expect(closing.status).toBe(400);
    expect(closing.body.error).toMatch(/outside/i);

    const lastHour = await book(zonedWallToUtc(day, '17:00', 'America/Chicago'));
    expect(lastHour.status).toBe(201);
  }, 90_000);

  test('availability states the zone and its UTC offset', async () => {
    const day = dateOut(6);
    const res = await request(app).get(`/api/workers/${workerId}/availability?date=${day}`);
    expect(res.status).toBe(200);
    expect(res.body.timeZone).toBe('America/Chicago');
    expect([-300, -360]).toContain(res.body.utcOffsetMinutes);
    expect(res.body.slots[0]).toBe('09:00');
    expect(res.body.slots).not.toContain('18:00');
  }, 60_000);
});
