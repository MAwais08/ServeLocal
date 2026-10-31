import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import jwt from 'jsonwebtoken';
import { validSlot } from './helpers/slot';

const app = createApp();

jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/test/image/upload/v1/gig.jpg'),
}));

const JWT_SECRET = process.env.JWT_SECRET || 'test-secret';

function generateToken(userId: string, role: string) {
  return jwt.sign({ userId, role }, JWT_SECRET, { expiresIn: '1h' });
}

describe('Worker Gig API Endpoints (/api/gigs)', () => {
  let categoryId: string;
  let hiddenCategoryId: string;
  let verifiedWorkerId: string;
  let verifiedWorkerToken: string;
  let unverifiedWorkerId: string;
  let unverifiedWorkerToken: string;
  let clientToken: string;

  beforeAll(async () => {
    // Create test categories
    const cat = await prisma.category.create({
      data: { name: 'Gig Test Category ' + Date.now(), group: 'Services', icon: 'wrench', active: true },
    });
    categoryId = cat.id;

    const hiddenCat = await prisma.category.create({
      data: { name: 'Gig Test Hidden Category ' + Date.now(), group: 'Services', icon: 'wrench', active: false },
    });
    hiddenCategoryId = hiddenCat.id;

    // Create verified active worker
    const worker = await prisma.worker.create({
      data: {
        email: `gigworker_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Gig Worker',
        categoryId,
        trade: 'Plumber',
        visitFee: 50.0,
        verificationStatus: 'APPROVED',
        subscriptionStatus: 'ACTIVE',
      },
    });
    verifiedWorkerId = worker.id;
    verifiedWorkerToken = generateToken(worker.id, 'WORKER');

    // Create unverified worker
    const unverifiedWorker = await prisma.worker.create({
      data: {
        email: `unverified_gig_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Unverified Worker',
        categoryId,
        trade: 'Painter',
        visitFee: 40.0,
        verificationStatus: 'PENDING',
        subscriptionStatus: 'INACTIVE',
      },
    });
    unverifiedWorkerId = unverifiedWorker.id;
    unverifiedWorkerToken = generateToken(unverifiedWorker.id, 'WORKER');

    // Create client
    const client = await prisma.client.create({
      data: {
        email: `gigclient_${Date.now()}@example.com`,
        passwordHash: 'hashed',
        fullName: 'Gig Client',
      },
    });
    clientToken = generateToken(client.id, 'CLIENT');
  });

  afterAll(async () => {
    await prisma.gig.deleteMany({ where: { categoryId } });
    await prisma.worker.deleteMany({ where: { id: { in: [verifiedWorkerId, unverifiedWorkerId] } } });
    await prisma.category.deleteMany({ where: { id: { in: [categoryId, hiddenCategoryId] } } });
    // Close this file's PrismaClient last, after all fixture cleanup — the disconnect
    // sits inside this hook (rather than a second `afterAll`) so it is guaranteed to
    // run after the deleteMany calls above; otherwise this file's Neon connection
    // pool leaks for the remainder of the suite.
    await prisma.$disconnect();
  });

  describe('POST /api/gigs (Create Gig)', () => {
    it('allows a verified, active worker to create a gig', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          categoryId,
          title: 'Pipe Leak Repair',
          description: 'Emergency leak repair for kitchen and bathroom pipes.',
          price: 120.0,
          priceType: 'FIXED',
          estimatedDurationMinutes: 60,
        });

      expect(res.status).toBe(201);
      expect(res.body).toHaveProperty('id');
      expect(res.body.title).toBe('Pipe Leak Repair');
      expect(res.body.workerId).toBe(verifiedWorkerId);
    });

    it('rejects unverified/unpaid worker with 403', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${unverifiedWorkerToken}`)
        .send({
          categoryId,
          title: 'Unverified Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(403);
    });

    it('rejects client role with 403', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${clientToken}`)
        .send({
          categoryId,
          title: 'Client Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(403);
    });

    it('rejects invalid or hidden categoryId with 400', async () => {
      const res = await request(app)
        .post('/api/gigs')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          categoryId: hiddenCategoryId,
          title: 'Hidden Cat Repair',
          description: 'Some description text here for test',
          price: 50.0,
        });

      expect(res.status).toBe(400);
    });
  });

  describe('GET /api/gigs/me', () => {
    it('returns worker own gigs list', async () => {
      const res = await request(app)
        .get('/api/gigs/me')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`);

      expect(res.status).toBe(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThanOrEqual(1);
    });
  });

  describe('GET /api/gigs (Public List & Search)', () => {
    it('lists active gigs with worker summary', async () => {
      const res = await request(app).get('/api/gigs');

      expect(res.status).toBe(200);
      expect(res.body).toHaveProperty('gigs');
      expect(Array.isArray(res.body.gigs)).toBe(true);
    });

    it('filters by categoryId', async () => {
      const res = await request(app).get(`/api/gigs?categoryId=${categoryId}`);

      expect(res.status).toBe(200);
      expect(res.body.gigs.every((g: any) => g.categoryId === categoryId)).toBe(true);
    });

    it('filters by search query substring', async () => {
      const res = await request(app).get('/api/gigs?query=Leak');

      expect(res.status).toBe(200);
      expect(res.body.gigs.some((g: any) => g.title.includes('Leak'))).toBe(true);
    });

    it("includes avgRating and reviewCount on each gig's worker, from real reviews", async () => {
      const ratedWorker = await prisma.worker.create({
        data: {
          email: `gig_rated_worker_${Date.now()}@example.com`,
          passwordHash: 'hashed',
          fullName: 'Rated Gig Worker',
          categoryId,
          trade: 'Electrician',
          visitFee: 60.0,
          verificationStatus: 'APPROVED',
          subscriptionStatus: 'ACTIVE',
        },
      });
      const ratedClient = await prisma.client.create({
        data: {
          email: `gig_rating_client_${Date.now()}@example.com`,
          passwordHash: 'hashed',
          fullName: 'Rating Client',
        },
      });

      const booking = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${generateToken(ratedClient.id, 'CLIENT')}`)
        .send({
          workerId: ratedWorker.id,
          scheduledAt: validSlot(),
          address: '142 Market St',
          description: 'Rewire a light fixture',
        });

      await request(app)
        .post(`/api/bookings/${booking.body.id}/accept`)
        .set('Authorization', `Bearer ${generateToken(ratedWorker.id, 'WORKER')}`);
      await request(app)
        .post(`/api/bookings/${booking.body.id}/complete`)
        .set('Authorization', `Bearer ${generateToken(ratedWorker.id, 'WORKER')}`)
        .send({ finalAmount: 60, cashConfirmed: true });
      await request(app)
        .post(`/api/bookings/${booking.body.id}/review`)
        .set('Authorization', `Bearer ${generateToken(ratedClient.id, 'CLIENT')}`)
        .send({ rating: 4 });

      const gig = await prisma.gig.create({
        data: {
          workerId: ratedWorker.id,
          categoryId,
          title: 'Rated Gig For Rating Test',
          description: 'A gig created to verify avgRating flows through.',
          price: 60.0,
        },
      });

      const listRes = await request(app).get('/api/gigs');
      const listedGig = listRes.body.gigs.find((g: any) => g.id === gig.id);
      expect(listedGig.worker.avgRating).toBe(4);
      expect(listedGig.worker.reviewCount).toBe(1);

      const detailRes = await request(app).get(`/api/gigs/${gig.id}`);
      expect(detailRes.body.worker.avgRating).toBe(4);
      expect(detailRes.body.worker.reviewCount).toBe(1);

      await prisma.review.deleteMany({ where: { bookingId: booking.body.id } });
      await prisma.gig.deleteMany({ where: { id: gig.id } });
      await prisma.booking.deleteMany({ where: { id: booking.body.id } });
      await prisma.client.deleteMany({ where: { id: ratedClient.id } });
      await prisma.worker.deleteMany({ where: { id: ratedWorker.id } });
    }, 45000);

    it('returns null avgRating and 0 reviewCount for a gig whose worker has no reviews', async () => {
      const res = await request(app).get('/api/gigs');
      const gigFromUnreviewedWorker = res.body.gigs.find((g: any) => g.worker.id === verifiedWorkerId);
      if (gigFromUnreviewedWorker) {
        expect(gigFromUnreviewedWorker.worker.avgRating).toBeNull();
        expect(gigFromUnreviewedWorker.worker.reviewCount).toBe(0);
      }
    });
  });

  describe('GET /api/gigs/:id (Detail & View Count)', () => {
    it('returns gig detail and increments view count', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Drain Inspection',
          description: 'Full camera inspection of drain pipes.',
          price: 80.0,
          priceType: 'FIXED',
        },
      });

      const res = await request(app).get(`/api/gigs/${created.id}`);

      expect(res.status).toBe(200);
      expect(res.body.id).toBe(created.id);

      const updated = await prisma.gig.findUnique({ where: { id: created.id } });
      expect(updated?.viewsCount).toBe(1);
    });

    it('returns 404 for nonexistent gig', async () => {
      const res = await request(app).get('/api/gigs/00000000-0000-0000-0000-000000000000');
      expect(res.status).toBe(404);
    });
  });

  describe('PATCH /api/gigs/:id (Update Gig)', () => {
    it('allows owner to update gig fields and toggle active state', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Old Title Test',
          description: 'Old description text goes here.',
          price: 90.0,
        },
      });

      const res = await request(app)
        .patch(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .send({
          title: 'New Title Test',
          active: false,
        });

      expect(res.status).toBe(200);
      expect(res.body.title).toBe('New Title Test');
      expect(res.body.active).toBe(false);
    });

    it('prevents non-owner from updating gig', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Protected Gig',
          description: 'Protected description text goes here.',
          price: 90.0,
        },
      });

      // A real worker who does not own the gig — requireAuth rejects tokens for nonexistent accounts.
      const res = await request(app)
        .patch(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${unverifiedWorkerToken}`)
        .send({ title: 'Hacked Title' });

      expect(res.status).toBe(403);
    });
  });

  describe('DELETE /api/gigs/:id', () => {
    it('allows owner to delete gig', async () => {
      const created = await prisma.gig.create({
        data: {
          workerId: verifiedWorkerId,
          categoryId,
          title: 'Gig To Delete',
          description: 'Gig description to delete goes here.',
          price: 50.0,
        },
      });

      const res = await request(app)
        .delete(`/api/gigs/${created.id}`)
        .set('Authorization', `Bearer ${verifiedWorkerToken}`);

      expect(res.status).toBe(200);
      expect(res.body.message).toContain('deleted');
    });
  });

  describe('POST /api/gigs/photos (Photo Upload)', () => {
    it('uploads a photo buffer and returns URL', async () => {
      const res = await request(app)
        .post('/api/gigs/photos')
        .set('Authorization', `Bearer ${verifiedWorkerToken}`)
        .attach('file', Buffer.from('fake-image-bytes'), 'test.jpg');

      expect(res.status).toBe(200);
      expect(res.body).toHaveProperty('photoUrl');
      expect(res.body.photoUrl).toContain('cloudinary');
    });
  });
});
