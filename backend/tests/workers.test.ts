import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

jest.mock('../src/services/cloudinary.service', () => ({
  uploadPrivateBuffer: jest.fn().mockResolvedValue('cld-private:verification_ids/test-doc.jpg'),
  signedDocumentUrl: jest.fn((ref: string | null) => ref),
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/test/image.jpg'),
}));

const app = createApp();
const email = 'worker-test@example.com';

async function getPlumbingCategoryId(): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  return category.id;
}

describe('Worker profile endpoints', () => {
  let token: string;
  let userId: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Marcus Johnson',
    phone: '+15555550068',
  });
    token = signupResponse.body.token;
    userId = signupResponse.body.user.id;
  });

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
    await prisma.worker.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a worker profile for the authenticated user', async () => {
    const categoryId = await getPlumbingCategoryId();
    const response = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75, serviceArea: 'San Francisco, CA' });

    expect(response.status).toBe(201);
    expect(response.body.trade).toBe('Master Plumber');
  });

  it('rejects a second profile for the same user', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });

    expect(response.status).toBe(409);
  });

  it('fetches a worker profile by userId', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({ where: { id: userId }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.trade).toBe('Master Plumber');
  });

  it('returns 404 for a worker profile whose subscription is not trialing or active', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    // subscriptionStatus defaults to INACTIVE -- no update needed.

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(404);
  });

  it('returns a worker profile when the subscription is trialing', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({ where: { id: userId }, data: { subscriptionStatus: 'TRIALING' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.trade).toBe('Master Plumber');
  });

  it('does not leak subscriptionStatus on the public profile endpoint', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({ where: { id: userId }, data: { subscriptionStatus: 'ACTIVE' } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.subscriptionStatus).toBeUndefined();
  });

  it('handles concurrent profile creation requests (TOCTOU race)', async () => {
    const categoryId = await getPlumbingCategoryId();
    const payload = { categoryId, trade: 'Master Plumber', visitFee: 75, serviceArea: 'San Francisco, CA' };

    const results = await Promise.all([
      request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send(payload),
      request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send(payload),
    ]);

    const statuses = results.map(r => r.status).sort();
    expect(statuses).toEqual([201, 409]);
  });

  it('rejects a profile with a nonexistent categoryId', async () => {
    const response = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Master Plumber', visitFee: 75, categoryId: '00000000-0000-0000-0000-000000000000' });

    expect(response.status).toBe(400);
  });

  it('returns 404 for a suspended worker even with an active subscription', async () => {
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({ where: { id: userId }, data: { subscriptionStatus: 'ACTIVE', suspended: true } });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(404);
  });

  it('rejects creating a worker profile with a hidden categoryId', async () => {
    const hiddenCategoryName = 'Worker Hidden Test Category';

    // Clean up any leftover category from previous runs
    await prisma.category.deleteMany({ where: { name: hiddenCategoryName } });

    try {
      const hiddenCategory = await prisma.category.create({
        data: { name: hiddenCategoryName, group: 'Test Group', icon: '🧪', active: false },
      });

      const response = await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send({ categoryId: hiddenCategory.id, trade: 'Master Plumber', visitFee: 75 });

      expect(response.status).toBe(400);
    } finally {
      await prisma.category.deleteMany({ where: { name: hiddenCategoryName } });
    }
  });

  describe('Document upload endpoints', () => {
    // Uploads are worker-only, but the outer beforeEach signs up a client.
    beforeEach(async () => {
      await prisma.client.deleteMany({ where: { email } });
      const workerSignup = await request(app).post('/api/auth/signup').send({
        email,
        password: 'supersecret123',
        fullName: 'Marcus Johnson',
        phone: '+15555550068',
        role: 'WORKER',
      });
      token = workerSignup.body.token;
    });

    it('uploads government ID document to Cloudinary and updates worker profile', async () => {
      const categoryId = await getPlumbingCategoryId();
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

      const response = await request(app)
        .post('/api/workers/me/id')
        .set('Authorization', `Bearer ${token}`)
        .attach('idDoc', Buffer.from('mock-id-file'), 'id.jpg');

      expect(response.status).toBe(200);
      expect(response.body.uploaded).toBe(true);
      // The document is private: no URL goes back to the app.
      expect(response.body.govIdUrl).toBeUndefined();
      expect(response.body.verificationStatus).toBe('PENDING');
      const stored = await prisma.worker.findUniqueOrThrow({ where: { email } });
      expect(stored.govIdUrl).toBe('cld-private:verification_ids/test-doc.jpg');
    });

    it('uploads insurance document to Cloudinary and updates worker profile', async () => {
      const categoryId = await getPlumbingCategoryId();
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${token}`)
        .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

      const response = await request(app)
        .post('/api/workers/me/insurance')
        .set('Authorization', `Bearer ${token}`)
        .attach('insuranceDoc', Buffer.from('mock-insurance-file'), 'insurance.jpg');

      expect(response.status).toBe(200);
      expect(response.body.uploaded).toBe(true);
      expect(response.body.insuranceDocUrl).toBeUndefined();
      expect(response.body.verificationStatus).toBe('PENDING');
    });
  });
});

describe('GET /api/workers/search', () => {
  const searchEmail = 'search-worker@example.com';
  const leakCheckEmail = 'leak-check-worker@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [searchEmail, leakCheckEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [searchEmail, leakCheckEmail] } } });
  });

  it('filters workers by categoryId', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: searchEmail,
      password: 'supersecret123',
      fullName: 'Search Worker',
    phone: '+15555550069',
  });
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({
      where: { id: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

    expect(response.status).toBe(200);
    expect(response.body.workers.length).toBeGreaterThan(0);
    expect(response.body.workers.every((w: { categoryId: string }) => w.categoryId === categoryId)).toBe(true);
  });

  it('returns an empty list for a category with no workers', async () => {
    const electrical = await prisma.category.findUniqueOrThrow({ where: { name: 'Tutoring' } });

    const response = await request(app).get(`/api/workers/search?categoryId=${electrical.id}`);

    expect(response.status).toBe(200);
    expect(response.body.workers).toEqual([]);
  });

  it('does not leak govIdUrl and insuranceDocUrl on public search endpoint', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: leakCheckEmail,
      password: 'supersecret123',
      fullName: 'Leak Check Worker',
    phone: '+15555550070',
  });
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });
    await prisma.worker.update({
      where: { id: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

    expect(response.status).toBe(200);
    expect(response.body.workers.length).toBeGreaterThan(0);

    const leakCheckWorker = response.body.workers.find(
      (w: { user: { fullName: string } }) => w.user.fullName === 'Leak Check Worker',
    );
    expect(leakCheckWorker).toBeDefined();

    // Verify sensitive fields are NOT present
    expect(leakCheckWorker.govIdUrl).toBeUndefined();
    expect(leakCheckWorker.insuranceDocUrl).toBeUndefined();

    // Verify safe fields ARE present (regression check for actual data)
    expect(leakCheckWorker.trade).toBe('Electrician');
  });

  it('excludes workers whose subscription is not trialing or active', async () => {
    const inactiveEmail = 'inactive-worker@example.com';
    const pastDueEmail = 'pastdue-worker@example.com';
    const cancelledEmail = 'cancelled-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();

      const inactiveSignup = await request(app).post('/api/auth/signup').send({
        email: inactiveEmail,
        password: 'supersecret123',
        fullName: 'Inactive Worker',
    phone: '+15555550071',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${inactiveSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      // subscriptionStatus defaults to INACTIVE -- no update needed.

      const pastDueSignup = await request(app).post('/api/auth/signup').send({
        email: pastDueEmail,
        password: 'supersecret123',
        fullName: 'Past Due Worker',
    phone: '+15555550072',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${pastDueSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.worker.update({
        where: { id: pastDueSignup.body.user.id },
        data: { subscriptionStatus: 'PAST_DUE' },
      });

      const cancelledSignup = await request(app).post('/api/auth/signup').send({
        email: cancelledEmail,
        password: 'supersecret123',
        fullName: 'Cancelled Worker',
    phone: '+15555550073',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${cancelledSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.worker.update({
        where: { id: cancelledSignup.body.user.id },
        data: { subscriptionStatus: 'CANCELED' },
      });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).not.toContain('Inactive Worker');
      expect(names).not.toContain('Past Due Worker');
      expect(names).not.toContain('Cancelled Worker');
    } finally {
      await prisma.client.deleteMany({ where: { email: { in: [inactiveEmail, pastDueEmail, cancelledEmail] } } });
      await prisma.worker.deleteMany({ where: { email: { in: [inactiveEmail, pastDueEmail, cancelledEmail] } } });
    }
  });

  it('includes workers whose subscription is trialing or active', async () => {
    const trialingEmail = 'trialing-worker@example.com';
    const activeEmail = 'active-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();

      const trialingSignup = await request(app).post('/api/auth/signup').send({
        email: trialingEmail,
        password: 'supersecret123',
        fullName: 'Trialing Worker',
    phone: '+15555550074',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${trialingSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.worker.update({
        where: { id: trialingSignup.body.user.id },
        data: { subscriptionStatus: 'TRIALING' },
      });

      const activeSignup = await request(app).post('/api/auth/signup').send({
        email: activeEmail,
        password: 'supersecret123',
        fullName: 'Active Worker',
    phone: '+15555550075',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${activeSignup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.worker.update({
        where: { id: activeSignup.body.user.id },
        data: { subscriptionStatus: 'ACTIVE' },
      });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).toContain('Trialing Worker');
      expect(names).toContain('Active Worker');
    } finally {
      await prisma.client.deleteMany({ where: { email: { in: [trialingEmail, activeEmail] } } });
      await prisma.worker.deleteMany({ where: { email: { in: [trialingEmail, activeEmail] } } });
    }
  });

  it('excludes a suspended worker from search results even with an active subscription', async () => {
    const suspendedEmail = 'suspended-active-worker@example.com';

    try {
      const categoryId = await getPlumbingCategoryId();
      const signup = await request(app).post('/api/auth/signup').send({
        email: suspendedEmail,
        password: 'supersecret123',
        fullName: 'Suspended Active Worker',
    phone: '+15555550076',
  });
      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${signup.body.token}`)
        .send({ categoryId, trade: 'Plumber', visitFee: 60 });
      await prisma.worker.update({
        where: { id: signup.body.user.id },
        data: { subscriptionStatus: 'ACTIVE', suspended: true },
      });

      const response = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);

      expect(response.status).toBe(200);
      const names = response.body.workers.map((w: { user: { fullName: string } }) => w.user.fullName);
      expect(names).not.toContain('Suspended Active Worker');
    } finally {
      await prisma.client.deleteMany({ where: { email: suspendedEmail } });
      await prisma.worker.deleteMany({ where: { email: suspendedEmail } });
    }
  });
});

describe('Worker profile aggregate rating', () => {
  const ratingClientEmail = 'rating-client@example.com';
  const ratingWorkerEmail = 'rating-worker@example.com';

  async function loginAndGetToken(loginEmail: string): Promise<string> {
    const res = await request(app).post('/api/auth/login').send({ email: loginEmail, password: 'supersecret123' });
    return res.body.token;
  }

  afterEach(async () => {
    await prisma.review.deleteMany({ where: { booking: { client: { email: ratingClientEmail } } } });
    await prisma.booking.deleteMany({ where: { client: { email: ratingClientEmail } } });
    await prisma.client.deleteMany({ where: { email: { in: [ratingClientEmail, ratingWorkerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [ratingClientEmail, ratingWorkerEmail] } } });
  });

  it('includes avgRating and reviewCount on a reviewed worker profile', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: ratingClientEmail,
      password: 'supersecret123',
      fullName: 'Rating Client',
    phone: '+15555550077',
  });
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: ratingWorkerEmail,
      password: 'supersecret123',
      fullName: 'Rating Worker',
    phone: '+15555550078',
  });
    const workerId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({
      where: { id: workerId },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const workerToken = await loginAndGetToken(ratingWorkerEmail);

    const created = await request(app)
      .post('/api/bookings')
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({
        workerId,
        scheduledAt: '2026-08-01T09:00:00.000Z',
        address: '142 Market St',
        description: 'Leak',
      });

    await request(app)
      .post(`/api/bookings/${created.body.id}/accept`)
      .set('Authorization', `Bearer ${workerToken}`);

    await request(app)
      .post(`/api/bookings/${created.body.id}/complete`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ finalAmount: 170, cashConfirmed: true });

    await request(app)
      .post(`/api/bookings/${created.body.id}/review`)
      .set('Authorization', `Bearer ${clientSignup.body.token}`)
      .send({ rating: 5 });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerId}`);
    expect(profileResponse.status).toBe(200);
    expect(profileResponse.body.avgRating).toBe(5);
    expect(profileResponse.body.reviewCount).toBe(1);

    const searchResponse = await request(app).get(`/api/workers/search?categoryId=${categoryId}`);
    const searchedWorker = searchResponse.body.workers.find((w: { userId: string }) => w.userId === workerId);
    expect(searchedWorker.avgRating).toBe(5);
    expect(searchedWorker.reviewCount).toBe(1);
  });

  it('returns null avgRating and 0 reviewCount for a worker with no reviews', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: ratingWorkerEmail,
      password: 'supersecret123',
      fullName: 'Rating Worker',
    phone: '+15555550079',
  });
    const categoryId = await getPlumbingCategoryId();

    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
    await prisma.worker.update({
      where: { id: workerSignup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const profileResponse = await request(app).get(`/api/workers/profile/${workerSignup.body.user.id}`);
    expect(profileResponse.status).toBe(200);
    expect(profileResponse.body.avgRating).toBeNull();
    expect(profileResponse.body.reviewCount).toBe(0);
  });

  it('does not let a client-directed review pollute a dual-role user\'s own worker rating', async () => {
    const dualRoleWorkerEmail = 'dual-role-worker@example.com';
    const dualRoleOtherWorkerEmail = 'dual-role-other-worker@example.com';

    try {
      // dual-role-worker has their own worker profile (they are a worker).
      const dualWorkerSignup = await request(app).post('/api/auth/signup').send({
        email: dualRoleWorkerEmail,
        password: 'supersecret123',
        fullName: 'Dual Role Worker',
    phone: '+15555550080',
  });
      const dualWorkerId = dualWorkerSignup.body.user.id;
      const categoryId = await getPlumbingCategoryId();

      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${dualWorkerSignup.body.token}`)
        .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });
      await prisma.worker.update({
        where: { id: dualWorkerId },
        data: { subscriptionStatus: 'ACTIVE' },
      });

      // A second worker, who dual-role-worker will book AS A CLIENT.
      const otherWorkerSignup = await request(app).post('/api/auth/signup').send({
        email: dualRoleOtherWorkerEmail,
        password: 'supersecret123',
        fullName: 'Dual Role Other Worker',
    phone: '+15555550081',
  });
      const otherWorkerId = otherWorkerSignup.body.user.id;

      await request(app)
        .post('/api/workers/profile')
        .set('Authorization', `Bearer ${otherWorkerSignup.body.token}`)
        .send({ categoryId, trade: 'Electrician', visitFee: 85 });

      const dualWorkerToken = await loginAndGetToken(dualRoleWorkerEmail);
      const otherWorkerToken = await loginAndGetToken(dualRoleOtherWorkerEmail);

      // dual-role-worker books the other worker, acting as the CLIENT this time.
      const created = await request(app)
        .post('/api/bookings')
        .set('Authorization', `Bearer ${dualWorkerToken}`)
        .send({
          workerId: otherWorkerId,
          scheduledAt: '2026-08-01T09:00:00.000Z',
          address: '142 Market St',
          description: 'Rewire outlet',
        });

      await request(app)
        .post(`/api/bookings/${created.body.id}/accept`)
        .set('Authorization', `Bearer ${otherWorkerToken}`);

      await request(app)
        .post(`/api/bookings/${created.body.id}/complete`)
        .set('Authorization', `Bearer ${otherWorkerToken}`)
        .send({ finalAmount: 100, cashConfirmed: true });

      // The other worker reviews dual-role-worker in their capacity as the CLIENT
      // of this booking (a client-directed review, targetWasWorker: false).
      await request(app)
        .post(`/api/bookings/${created.body.id}/review`)
        .set('Authorization', `Bearer ${otherWorkerToken}`)
        .send({ rating: 5 });

      // dual-role-worker's own public WORKER profile must not reflect this
      // client-directed review — they have zero worker-directed reviews.
      const profileResponse = await request(app).get(`/api/workers/profile/${dualWorkerId}`);
      expect(profileResponse.status).toBe(200);
      expect(profileResponse.body.avgRating).toBeNull();
      expect(profileResponse.body.reviewCount).toBe(0);
    } finally {
      await prisma.review.deleteMany({ where: { booking: { client: { email: dualRoleWorkerEmail } } } });
      await prisma.booking.deleteMany({ where: { client: { email: dualRoleWorkerEmail } } });
      await prisma.client.deleteMany({ where: { email: { in: [dualRoleWorkerEmail, dualRoleOtherWorkerEmail] } } });
      await prisma.worker.deleteMany({ where: { email: { in: [dualRoleWorkerEmail, dualRoleOtherWorkerEmail] } } });
    }
  });
});
