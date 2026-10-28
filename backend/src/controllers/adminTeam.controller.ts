import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AdminRequest } from '../middleware/adminAuth';
import { forgetAccountStatus } from '../middleware/auth';
import { audit } from '../services/audit.service';

const updateSchema = z.object({ active: z.boolean() });

export async function listTeam(_req: AdminRequest, res: Response): Promise<void> {
  const admins = await prisma.admin.findMany({
    orderBy: { createdAt: 'asc' },
    select: { id: true, email: true, role: true, active: true, lastLoginAt: true, createdAt: true },
  });
  res.json({ admins });
}

// Deactivation is the revoke switch: requireAdminAuth re-reads `active` on every request.
export async function setAdminActive(req: AdminRequest, res: Response): Promise<void> {
  if (req.admin!.role !== 'SUPER_ADMIN') {
    res.status(403).json({ error: 'Only a super admin can change team access' });
    return;
  }
  const parsed = updateSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  if (req.params.id === req.admin!.id) {
    res.status(400).json({ error: 'You cannot change your own access' });
    return;
  }
  const target = await prisma.admin.findUnique({ where: { id: req.params.id }, select: { id: true } });
  if (!target) {
    res.status(404).json({ error: 'Admin not found' });
    return;
  }
  const updated = await prisma.admin.update({
    where: { id: target.id },
    data: { active: parsed.data.active },
    select: { id: true, email: true, role: true, active: true },
  });
  forgetAccountStatus(target.id);
  await audit(req.admin!.id, parsed.data.active ? 'admin.activated' : 'admin.deactivated', 'admin', target.id);
  res.json(updated);
}

export async function getMe(req: AdminRequest, res: Response): Promise<void> {
  const admin = await prisma.admin.findUnique({ where: { id: req.admin!.id }, select: { id: true, email: true, role: true } });
  res.json(admin);
}
