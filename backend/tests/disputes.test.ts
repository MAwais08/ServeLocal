import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { signToken } from '../src/utils/jwt';
import { createTestAdmin } from './helpers/admin';

// Staging DB round trips are slow and this file makes many.
jest.setTimeout(120000);

const app = createApp();
const tag = 'dispute-test';
const emails = { client: `${tag}-client@example.com`, worker: `${tag}-worker@example.com`, other: `${tag}-other@example.com` };

let clientId: string;
let workerId: string;
let otherId: string;
let bookingId: string;
let clientToken: string;
let otherToken: string;
let adminToken: string;
let adminId: string;

async function cleanup(): Promise<void> {
  await prisma.dispute.deleteMany({ where: { booking: { client: { email: emails.client } } } });
  await prisma.booking.deleteMany({ where: { client: { email: emails.client } } });
  await prisma.client.deleteMany({ where: { email: { in: [emails.client, emails.other] } } });
  await prisma.worker.deleteMany({ where: { email: emails.worker } });
  await prisma.admin.deleteMany({ where: { email: 'admin-test@example.com' } });
}

beforeAll(async () => {
  await cleanup();
  const category = await prisma.category.findFirstOrThrow();
  clientId = (await prisma.client.create({ data: { email: emails.client, passwordHash: 'x', fullName: 'Dispute Client' } })).id;
  otherId = (await prisma.client.create({ data: { email: emails.other, passwordHash: 'x', fullName: 'Other Client' } })).id;
  workerId = (
    await prisma.worker.create({
      data: { email: emails.worker, passwordHash: 'x', fullName: 'Dispute Worker', categoryId: category.id, trade: 'Plumber', visitFee: 50 },
    })
  ).id;
  bookingId = (
    await prisma.booking.create({
      data: { clientId, workerId, scheduledAt: new Date(), address: '1 Main St', description: 'Leak', status: 'COMPLETED' },
    })
  ).id;
  clientToken = signToken({ userId: clientId, role: 'CLIENT' });
  otherToken = signToken({ userId: otherId, role: 'CLIENT' });
  const admin = await createTestAdmin();
  adminToken = admin.token;
  adminId = admin.id;
});

afterAll(async () => {
  await cleanup();
  await prisma.$disconnect();
});

describe('disputes', () => {
  let disputeId: string;

  it('a party can report their own booking; a stranger gets 404', async () => {
    const ok = await request(app)
      .post('/api/disputes')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ bookingId, issueType: 'NO_SHOW', description: 'Worker never arrived.' });
    expect(ok.status).toBe(201);
    expect(ok.body.label).toMatch(/^D-\d{3,}$/);
    disputeId = ok.body.id;

    const stranger = await request(app)
      .post('/api/disputes')
      .set('Authorization', `Bearer ${otherToken}`)
      .send({ bookingId, issueType: 'QUALITY', description: 'Not my booking at all.' });
    expect(stranger.status).toBe(404);
  });

  it('rejects a second open report on the same booking', async () => {
    const dup = await request(app)
      .post('/api/disputes')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ bookingId, issueType: 'LATE', description: 'Reporting again for the same job.' });
    expect(dup.status).toBe(409);
  });

  it('the reporter sees it in /mine without internal fields', async () => {
    const mine = await request(app).get('/api/disputes/mine').set('Authorization', `Bearer ${clientToken}`);
    expect(mine.status).toBe(200);
    expect(mine.body.disputes[0].id).toBe(disputeId);
    expect(mine.body.disputes[0].assignedAdminId).toBeUndefined();
    expect(mine.body.disputes[0].notes).toBeUndefined();
  });

  it('admin routes reject non-admins', async () => {
    const res = await request(app).get('/api/admin/disputes').set('Authorization', `Bearer ${clientToken}`);
    expect(res.status).toBe(403);
  });

  it('admin lists, opens, notes, and resolves with a suspension', async () => {
    const auth = { Authorization: `Bearer ${adminToken}` };

    const list = await request(app).get('/api/admin/disputes?status=OPEN').set(auth);
    expect(list.status).toBe(200);
    expect(list.body.disputes.some((d: { id: string }) => d.id === disputeId)).toBe(true);
    expect(list.body.counts.OPEN).toBeGreaterThanOrEqual(1);

    const detail = await request(app).get(`/api/admin/disputes/${disputeId}`).set(auth);
    expect(detail.status).toBe(200);
    expect(detail.body.client.email).toBe(emails.client);
    expect(detail.body.worker.email).toBe(emails.worker);

    const patched = await request(app).patch(`/api/admin/disputes/${disputeId}`).set(auth).send({ status: 'IN_REVIEW', assignToMe: true });
    expect(patched.body.status).toBe('IN_REVIEW');
    expect(patched.body.assignedAdminId).toBe(adminId);

    const note = await request(app).post(`/api/admin/disputes/${disputeId}/notes`).set(auth).send({ body: 'Called the worker.' });
    expect(note.status).toBe(201);

    const resolved = await request(app)
      .post(`/api/admin/disputes/${disputeId}/resolve`)
      .set(auth)
      .send({ resolutionNote: 'Confirmed no-show; worker suspended.', suspend: 'WORKER' });
    expect(resolved.status).toBe(200);
    expect(resolved.body.status).toBe('RESOLVED');
    expect((await prisma.worker.findUniqueOrThrow({ where: { id: workerId } })).suspended).toBe(true);

    const again = await request(app).post(`/api/admin/disputes/${disputeId}/resolve`).set(auth).send({ resolutionNote: 'Second try.' });
    expect(again.status).toBe(409);
  });

  it('dashboard returns totals, attention counts and recent activity', async () => {
    const res = await request(app).get('/api/admin/dashboard').set('Authorization', `Bearer ${adminToken}`);
    expect(res.status).toBe(200);
    expect(res.body.totals.workers).toBeGreaterThanOrEqual(1);
    expect(res.body.bookingsByDay).toHaveLength(7);
    expect(res.body.recentActivity.some((a: { action: string }) => a.action === 'dispute.resolved')).toBe(true);
  });
});
