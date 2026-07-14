import { Request, Response } from 'express';
import { prisma } from '../lib/prisma';

export async function listCategories(_req: Request, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({ where: { active: true }, orderBy: { sortOrder: 'asc' } });

  const groupOrder: string[] = [];
  const byGroup = new Map<string, Array<{ id: string; name: string; icon: string }>>();

  for (const category of categories) {
    if (!byGroup.has(category.group)) {
      byGroup.set(category.group, []);
      groupOrder.push(category.group);
    }
    byGroup.get(category.group)!.push({ id: category.id, name: category.name, icon: category.icon });
  }

  const groups = groupOrder.map((group) => ({ group, categories: byGroup.get(group)! }));

  res.status(200).json({ groups });
}
