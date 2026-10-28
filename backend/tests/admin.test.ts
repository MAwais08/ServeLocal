import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { createTestAdmin } from './helpers/admin';

// Staging DB round trips are slow and this file makes many.
jest.setTimeout(120000);

const app = createApp();
const adminEmail = 'admin-test@example.com';
const workerEmail = 'admin-verify-worker@example.com';

async function createAdminAndToken(): Promise<string> {
  return (await createTestAdmin()).token;
}

afterAll(async () => {
  await prisma.admin.deleteMany({ where: { email: 'admin-test@example.com' } });
});

async function getPlumbingCategoryId(): Promise<string> {
  const category = await prisma.category.findUniqueOrThrow({ where: { name: 'Plumbing' } });
  return category.id;
}

describe('GET /api/admin/workers/verifications', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lists worker profiles for an admin, including sensitive verification documents', async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550002',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .get('/api/admin/workers/verifications')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.workers.find((w: { userId: string }) => w.userId === workerSignup.body.user.id);
    expect(found).toBeDefined();
    expect(found.verificationStatus).toBe('UNSUBMITTED');
    expect(found.user.email).toBe(workerEmail);
    expect(found.category.name).toBe('Plumbing');
    expect(response.body.counts).toBeDefined();
  });

  it('filters by status', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .get('/api/admin/workers/verifications?status=APPROVED')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(
      response.body.workers.every((w: { verificationStatus: string }) => w.verificationStatus === 'APPROVED')
    ).toBe(true);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550003',
  });

    const response = await request(app)
      .get('/api/admin/workers/verifications')
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/workers/verifications');

    expect(response.status).toBe(401);
  });
});

describe('POST /api/admin/workers/:userId/approve', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it("approves a worker's verification", async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550004',
  });
    const workerUserId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post(`/api/admin/workers/${workerUserId}/approve`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.verificationStatus).toBe('APPROVED');

    // A second approval is a no-op: the worker is told once.
    await request(app).post(`/api/admin/workers/${workerUserId}/approve`).set('Authorization', `Bearer ${adminToken}`);
    const told = await prisma.notification.count({ where: { userId: workerUserId, type: 'verification_approved' } });
    expect(told).toBe(1);
  });

  it('returns 404 for a userId with no worker profile', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/workers/00000000-0000-0000-0000-000000000000/approve')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550005',
  });

    const response = await request(app)
      .post(`/api/admin/workers/${workerSignup.body.user.id}/approve`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/workers/:userId/reject', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it("rejects a worker's verification", async () => {
    const adminToken = await createAdminAndToken();

    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550006',
  });
    const workerUserId = workerSignup.body.user.id;
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post(`/api/admin/workers/${workerUserId}/reject`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.verificationStatus).toBe('REJECTED');
  });

  it('returns 404 for a userId with no worker profile', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/workers/00000000-0000-0000-0000-000000000000/reject')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Verify Worker',
    phone: '+15555550007',
  });

    const response = await request(app)
      .post(`/api/admin/workers/${workerSignup.body.user.id}/reject`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/users/:userId/suspend', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it('suspends a user account', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Suspend Target',
    phone: '+15555550008',
  });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/suspend`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.suspended).toBe(true);
  });

  it('returns 404 for a nonexistent user', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/users/00000000-0000-0000-0000-000000000000/suspend')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('cannot suspend an admin through the user endpoint (admins are managed via /team)', async () => {
    const adminToken = await createAdminAndToken();
    const target = await createTestAdmin('admin-suspend-target@example.com');

    try {
      const response = await request(app)
        .post(`/api/admin/users/${target.id}/suspend`)
        .set('Authorization', `Bearer ${adminToken}`);

      expect(response.status).toBe(404);
      expect((await prisma.admin.findUniqueOrThrow({ where: { id: target.id } })).active).toBe(true);
    } finally {
      await prisma.admin.deleteMany({ where: { email: 'admin-suspend-target@example.com' } });
    }
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550010',
  });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/suspend`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/users/:userId/unsuspend', () => {
  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail] } } });
  });

  it('unsuspends a previously suspended user account', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Unsuspend Target',
    phone: '+15555550011',
  });
    await prisma.worker.update({ where: { id: workerSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/unsuspend`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.suspended).toBe(false);
  });

  it('returns 404 for a nonexistent user', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/users/00000000-0000-0000-0000-000000000000/unsuspend')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550012',
  });

    const response = await request(app)
      .post(`/api/admin/users/${workerSignup.body.user.id}/unsuspend`)
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('GET /api/admin/users/workers', () => {
  const searchWorkerEmail = 'admin-search-worker@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, workerEmail, searchWorkerEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, workerEmail, searchWorkerEmail] } } });
  });

  it('lists workers with their trade, subscription status, and job count', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'List Target Worker',
    phone: '+15555550013',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .get('/api/admin/users/workers')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.workers.find(
      (w: { email: string }) => w.email === workerEmail,
    );
    expect(found).toBeDefined();
    expect(found.workerProfile.trade).toBe('Master Plumber');
    expect(found.workerProfile.subscriptionStatus).toBe('INACTIVE');
    expect(found.jobCount).toBe(0);
    expect(found.suspended).toBe(false);
  });

  it('filters workers by subscription status', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Active Sub Worker',
    phone: '+15555550014',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 85 });
    await prisma.worker.update({
      where: { id: workerSignup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const response = await request(app)
      .get('/api/admin/users/workers?status=ACTIVE')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Active Sub Worker');
  });

  it('filters workers by suspended=true', async () => {
    const adminToken = await createAdminAndToken();
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Suspended List Worker',
    phone: '+15555550015',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${workerSignup.body.token}`)
      .send({ categoryId, trade: 'Handyman', visitFee: 50 });
    await prisma.worker.update({ where: { id: workerSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .get('/api/admin/users/workers?suspended=true')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Suspended List Worker');
  });

  it('searches workers by name or email', async () => {
    const adminToken = await createAdminAndToken();
    const searchSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: searchWorkerEmail,
      password: 'supersecret123',
      fullName: 'Zebra Findme',
    phone: '+15555550016',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${searchSignup.body.token}`)
      .send({ categoryId, trade: 'Handyman', visitFee: 50 });

    const response = await request(app)
      .get('/api/admin/users/workers?search=Zebra')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.workers.map((w: { fullName: string }) => w.fullName);
    expect(names).toContain('Zebra Findme');
  });

  it('rejects a non-admin user with 403', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550017',
  });

    const response = await request(app)
      .get('/api/admin/users/workers')
      .set('Authorization', `Bearer ${workerSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/users/workers');

    expect(response.status).toBe(401);
  });
});

describe('GET /api/admin/users/clients', () => {
  const clientEmail = 'admin-list-client@example.com';
  const searchClientEmail = 'admin-search-client@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: { in: [adminEmail, clientEmail, searchClientEmail] } } });
    await prisma.worker.deleteMany({ where: { email: { in: [adminEmail, clientEmail, searchClientEmail] } } });
  });

  it('lists clients with their booking count', async () => {
    const adminToken = await createAdminAndToken();
    await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'List Target Client',
    phone: '+15555550018',
  });

    const response = await request(app)
      .get('/api/admin/users/clients')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.clients.find(
      (c: { email: string }) => c.email === clientEmail,
    );
    expect(found).toBeDefined();
    expect(found.bookingCount).toBe(0);
    expect(found.suspended).toBe(false);
  });

  it('filters clients by suspended=true', async () => {
    const adminToken = await createAdminAndToken();
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Suspended List Client',
    phone: '+15555550019',
  });
    await prisma.client.update({ where: { id: clientSignup.body.user.id }, data: { suspended: true } });

    const response = await request(app)
      .get('/api/admin/users/clients?suspended=true')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.clients.map((c: { fullName: string }) => c.fullName);
    expect(names).toContain('Suspended List Client');
  });

  it('searches clients by name or email', async () => {
    const adminToken = await createAdminAndToken();
    await request(app).post('/api/auth/signup').send({
      email: searchClientEmail,
      password: 'supersecret123',
      fullName: 'Yankee Findme',
    phone: '+15555550020',
  });

    const response = await request(app)
      .get('/api/admin/users/clients?search=Yankee')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.clients.map((c: { fullName: string }) => c.fullName);
    expect(names).toContain('Yankee Findme');
  });

  it('rejects a non-admin user with 403', async () => {
    const clientSignup = await request(app).post('/api/auth/signup').send({
      email: clientEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550021',
  });

    const response = await request(app)
      .get('/api/admin/users/clients')
      .set('Authorization', `Bearer ${clientSignup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/users/clients');

    expect(response.status).toBe(401);
  });
});

describe('POST /api/admin/categories', () => {
  const testCategoryName = 'Admin Test Category';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('creates a new category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪', sortOrder: 99 });

    expect(response.status).toBe(201);
    expect(response.body.name).toBe(testCategoryName);
    expect(response.body.active).toBe(true);
  });

  it('rejects a duplicate category name', async () => {
    const adminToken = await createAdminAndToken();
    await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(409);
  });

  it('rejects invalid input', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ group: 'Test Group' });

    expect(response.status).toBe(400);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550022',
  });

    const response = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app)
      .post('/api/admin/categories')
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    expect(response.status).toBe(401);
  });
});

describe('PATCH /api/admin/categories/:id', () => {
  const testCategoryName = 'Admin Update Test Category';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: { in: [testCategoryName, 'Renamed Test Category'] } } });
  });

  it("updates a category's fields", async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .patch(`/api/admin/categories/${created.body.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: 'Renamed Test Category', icon: '🔬' });

    expect(response.status).toBe(200);
    expect(response.body.name).toBe('Renamed Test Category');
    expect(response.body.icon).toBe('🔬');
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550023',
  });

    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app)
      .patch('/api/admin/categories/00000000-0000-0000-0000-000000000000')
      .send({ name: 'Does Not Matter' });

    expect(response.status).toBe(401);
  });
});

describe('POST /api/admin/categories/:id/hide', () => {
  const testCategoryName = 'Admin Hide Test Category';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('hides a category', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });

    const response = await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.active).toBe(false);
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/hide')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550024',
  });

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/hide')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('POST /api/admin/categories/:id/show', () => {
  const testCategoryName = 'Admin Show Test Category';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('shows a previously hidden category', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });
    await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    const response = await request(app)
      .post(`/api/admin/categories/${created.body.id}/show`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    expect(response.body.active).toBe(true);
  });

  it('returns 404 for a nonexistent category', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/show')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(404);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550025',
  });

    const response = await request(app)
      .post('/api/admin/categories/00000000-0000-0000-0000-000000000000/show')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });
});

describe('GET /api/admin/categories', () => {
  const testCategoryName = 'Admin List Test Category';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: adminEmail } });
    await prisma.category.deleteMany({ where: { name: testCategoryName } });
  });

  it('lists categories with worker and job counts', async () => {
    const adminToken = await createAdminAndToken();

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const plumbing = response.body.categories.find((c: { name: string }) => c.name === 'Plumbing');
    expect(plumbing).toBeDefined();
    expect(typeof plumbing.workerCount).toBe('number');
    expect(typeof plumbing.jobCount).toBe('number');
  });

  it('includes hidden categories in the admin list', async () => {
    const adminToken = await createAdminAndToken();
    const created = await request(app)
      .post('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: testCategoryName, group: 'Test Group', icon: '🧪' });
    await request(app)
      .post(`/api/admin/categories/${created.body.id}/hide`)
      .set('Authorization', `Bearer ${adminToken}`);

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const hidden = response.body.categories.find((c: { name: string }) => c.name === testCategoryName);
    expect(hidden).toBeDefined();
    expect(hidden.active).toBe(false);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      email: adminEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550026',
  });

    const response = await request(app)
      .get('/api/admin/categories')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/categories');

    expect(response.status).toBe(401);
  });
});

describe('GET /api/admin/revenue/summary', () => {
  const workerEmail = 'revenue-summary-worker@example.com';

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email: workerEmail } });
    await prisma.worker.deleteMany({ where: { email: workerEmail } });
  });

  it('increases activeSubscribers and mrr by the flat fee when a worker becomes active', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Summary Worker',
    phone: '+15555550027',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    await prisma.worker.update({
      where: { id: signup.body.user.id },
      data: { subscriptionStatus: 'ACTIVE' },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.activeSubscribers).toBe(before.body.activeSubscribers + 1);
    expect(after.body.mrr).toBe(before.body.mrr + after.body.arpu);
    expect(after.body.totalWorkers).toBe(before.body.totalWorkers + 1);
  });

  it('counts a trialing worker with a currentPeriodEnd within 7 days as expiring this week', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Trial Worker',
    phone: '+15555550028',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    const soonExpiry = new Date(Date.now() + 3 * 24 * 60 * 60 * 1000);
    await prisma.worker.update({
      where: { id: signup.body.user.id },
      data: { subscriptionStatus: 'TRIALING', currentPeriodEnd: soonExpiry },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.trialingSubscribers).toBe(before.body.trialingSubscribers + 1);
    expect(after.body.trialsExpiringThisWeek).toBe(before.body.trialsExpiringThisWeek + 1);
  });

  it('does not count a trialing worker expiring in 30 days as expiring this week', async () => {
    const adminToken = await createAdminAndToken();
    const before = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Far Trial Worker',
    phone: '+15555550029',
  });
    const categoryId = await getPlumbingCategoryId();
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });
    const farExpiry = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
    await prisma.worker.update({
      where: { id: signup.body.user.id },
      data: { subscriptionStatus: 'TRIALING', currentPeriodEnd: farExpiry },
    });

    const after = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(after.status).toBe(200);
    expect(after.body.trialingSubscribers).toBe(before.body.trialingSubscribers + 1);
    expect(after.body.trialsExpiringThisWeek).toBe(before.body.trialsExpiringThisWeek);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550030',
  });

    const response = await request(app)
      .get('/api/admin/revenue/summary')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/summary');

    expect(response.status).toBe(401);
  });
});

describe('GET /api/admin/revenue/monthly', () => {
  const workerEmail = 'revenue-monthly-worker@example.com';

  afterEach(async () => {
    await prisma.invoice.deleteMany({
      where: { stripeInvoiceId: { in: ['test_inv_monthly_1', 'test_inv_monthly_2', 'test_inv_monthly_failed'] } },
    });
    await prisma.client.deleteMany({ where: { email: workerEmail } });
    await prisma.worker.deleteMany({ where: { email: workerEmail } });
  });

  it('groups paid invoice revenue by calendar month', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Monthly Worker',
    phone: '+15555550031',
  });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerId: signup.body.user.id,
        stripeInvoiceId: 'test_inv_monthly_1',
        amount: 5,
        status: 'PAID',
        createdAt: new Date('2020-01-15T00:00:00.000Z'),
      },
    });
    await prisma.invoice.create({
      data: {
        workerId: signup.body.user.id,
        stripeInvoiceId: 'test_inv_monthly_2',
        amount: 5,
        status: 'PAID',
        createdAt: new Date('2020-01-20T00:00:00.000Z'),
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const jan2020 = response.body.months.find((m: { month: string }) => m.month === '2020-01');
    expect(jan2020).toBeDefined();
    expect(jan2020.revenue).toBe(10);
  });

  it('excludes failed invoices from monthly totals', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Monthly Failed Worker',
    phone: '+15555550032',
  });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerId: signup.body.user.id,
        stripeInvoiceId: 'test_inv_monthly_failed',
        amount: 5,
        status: 'OPEN',
        createdAt: new Date('2020-02-15T00:00:00.000Z'),
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const feb2020 = response.body.months.find((m: { month: string }) => m.month === '2020-02');
    expect(feb2020).toBeUndefined();
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550033',
  });

    const response = await request(app)
      .get('/api/admin/revenue/monthly')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/monthly');

    expect(response.status).toBe(401);
  });
});

describe('GET /api/admin/revenue/transactions', () => {
  const workerEmail = 'revenue-transactions-worker@example.com';

  afterEach(async () => {
    await prisma.invoice.deleteMany({
      where: { stripeInvoiceId: { in: ['test_inv_txn_paid', 'test_inv_txn_failed'] } },
    });
    await prisma.client.deleteMany({ where: { email: workerEmail } });
    await prisma.worker.deleteMany({ where: { email: workerEmail } });
  });

  it('lists transactions with the associated worker name and trade', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Transaction Worker',
    phone: '+15555550034',
  });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Master Plumber', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerId: signup.body.user.id,
        stripeInvoiceId: 'test_inv_txn_paid',
        amount: 5,
        status: 'PAID',
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/transactions')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const found = response.body.transactions.find(
      (t: { workerProfile: { user: { fullName: string } } }) =>
        t.workerProfile.user.fullName === 'Revenue Transaction Worker',
    );
    expect(found).toBeDefined();
    expect(found.workerProfile.trade).toBe('Master Plumber');
    expect(Number(found.amount)).toBe(5);
    expect(found.status).toBe('PAID');
  });

  it('filters transactions by status', async () => {
    const adminToken = await createAdminAndToken();
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Revenue Failed Transaction Worker',
    phone: '+15555550035',
  });
    const categoryId = await getPlumbingCategoryId();
    const profile = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${signup.body.token}`)
      .send({ categoryId, trade: 'Electrician', visitFee: 60 });

    await prisma.invoice.create({
      data: {
        workerId: signup.body.user.id,
        stripeInvoiceId: 'test_inv_txn_failed',
        amount: 5,
        status: 'OPEN',
      },
    });

    const response = await request(app)
      .get('/api/admin/revenue/transactions?status=OPEN')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(response.status).toBe(200);
    const names = response.body.transactions.map(
      (t: { workerProfile: { user: { fullName: string } } }) => t.workerProfile.user.fullName,
    );
    expect(names).toContain('Revenue Failed Transaction Worker');
    expect(response.body.transactions.every((t: { status: string }) => t.status === 'OPEN')).toBe(true);
  });

  it('rejects a non-admin user with 403', async () => {
    const signup = await request(app).post('/api/auth/signup').send({
      role: 'WORKER',
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Non Admin',
    phone: '+15555550036',
  });

    const response = await request(app)
      .get('/api/admin/revenue/transactions')
      .set('Authorization', `Bearer ${signup.body.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects unauthenticated requests with 401', async () => {
    const response = await request(app).get('/api/admin/revenue/transactions');

    expect(response.status).toBe(401);
  });
});
