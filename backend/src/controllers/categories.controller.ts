import { Request, Response } from 'express';
import { prisma } from '../lib/prisma';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

export async function listCategories(_req: Request, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({ where: { active: true }, orderBy: { sortOrder: 'asc' } });

  // Count only workers a client could actually reach — the same gate
  // `searchWorkers` applies (not suspended, subscription TRIALING/ACTIVE) —
  // so the number never contradicts the search results behind it.
  const discoverableByCategory = await prisma.worker.groupBy({
    by: ['categoryId'],
    where: {
      suspended: false,
      subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
    },
    _count: { _all: true },
  });
  const countByCategoryId = new Map(
    discoverableByCategory.map((row) => [row.categoryId, row._count._all]),
  );

  const groupOrder: string[] = [];
  const byGroup = new Map<
    string,
    Array<{ id: string; name: string; icon: string; activeWorkerCount: number }>
  >();

  for (const category of categories) {
    if (!byGroup.has(category.group)) {
      byGroup.set(category.group, []);
      groupOrder.push(category.group);
    }
    byGroup.get(category.group)!.push({
      id: category.id,
      name: category.name,
      icon: category.icon,
      activeWorkerCount: countByCategoryId.get(category.id) ?? 0,
    });
  }

  const groups = groupOrder.map((group) => ({ group, categories: byGroup.get(group)! }));

  res.status(200).json({ groups });
}
