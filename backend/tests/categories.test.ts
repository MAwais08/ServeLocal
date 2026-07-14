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
