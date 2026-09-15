import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('GET /api/categories', () => {
  it('returns categories grouped by group name', async () => {
    const response = await request(app).get('/api/categories');

    expect(response.status).toBe(200);
    expect(Array.isArray(response.body.groups)).toBe(true);

    const homeRepair = response.body.groups.find((g: { group: string }) => g.group === 'Home Repair');
    expect(homeRepair).toBeDefined();
    expect(homeRepair.categories.length).toBeGreaterThan(0);

    const plumbing = homeRepair.categories.find((c: { name: string }) => c.name === 'Plumbing');
    expect(plumbing).toBeDefined();
    expect(plumbing.icon).toBe('🔧');
  });
});

describe('GET /api/categories — hidden category exclusion', () => {
  const hiddenCategoryName = 'Public Hidden Test Category';

  afterEach(async () => {
    await prisma.category.deleteMany({ where: { name: hiddenCategoryName } });
  });

  it('excludes hidden categories from the public list', async () => {
    await prisma.category.create({
      data: { name: hiddenCategoryName, group: 'Test Group', icon: '🧪', active: false },
    });

    const response = await request(app).get('/api/categories');

    expect(response.status).toBe(200);
    const allCategoryNames = response.body.groups.flatMap(
      (g: { categories: Array<{ name: string }> }) => g.categories.map((c) => c.name),
    );
    expect(allCategoryNames).not.toContain(hiddenCategoryName);
  });
});

describe('GET /api/categories — worker count reflects only discoverable workers', () => {
  const categoryName = 'Count Gate Test Category';
  const emailTag = 'cat-count-test';

  afterEach(async () => {
    await prisma.worker.deleteMany({ where: { email: { contains: emailTag } } });
    await prisma.category.deleteMany({ where: { name: categoryName } });
  });

  it('counts only non-suspended TRIALING/ACTIVE workers, excluding suspended and unsubscribed ones', async () => {
    const category = await prisma.category.create({
      data: { name: categoryName, group: 'Count Gate Test Group', icon: '🧪', active: true, sortOrder: 999 },
    });

    const base = {
      passwordHash: 'x',
      fullName: 'Count Gate Worker',
      categoryId: category.id,
      trade: 'Tester',
      visitFee: 50,
    };
    await prisma.worker.create({
      data: { ...base, email: `active-${emailTag}@example.com`, subscriptionStatus: 'ACTIVE', suspended: false },
    });
    await prisma.worker.create({
      data: { ...base, email: `trialing-${emailTag}@example.com`, subscriptionStatus: 'TRIALING', suspended: false },
    });
    // Excluded: suspended (even though ACTIVE), plus INACTIVE and PAST_DUE.
    await prisma.worker.create({
      data: { ...base, email: `suspended-${emailTag}@example.com`, subscriptionStatus: 'ACTIVE', suspended: true },
    });
    await prisma.worker.create({
      data: { ...base, email: `inactive-${emailTag}@example.com`, subscriptionStatus: 'INACTIVE', suspended: false },
    });
    await prisma.worker.create({
      data: { ...base, email: `pastdue-${emailTag}@example.com`, subscriptionStatus: 'PAST_DUE', suspended: false },
    });

    const response = await request(app).get('/api/categories');
    expect(response.status).toBe(200);

    const cat = response.body.groups
      .flatMap((g: { categories: Array<{ name: string; activeWorkerCount: number }> }) => g.categories)
      .find((c: { name: string }) => c.name === categoryName);

    expect(cat).toBeDefined();
    expect(cat.activeWorkerCount).toBe(2);
  });
});

// File-scoped teardown: this file has several top-level `describe` blocks, so the
// disconnect lives here rather than inside one of them — it must close the
// PrismaClient this file's isolated module registry created once every test in
// the file has run, or its Neon connection pool leaks for the rest of the suite.
afterAll(async () => {
  await prisma.$disconnect();
});
