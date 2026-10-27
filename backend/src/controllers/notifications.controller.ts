import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const deviceSchema = z.object({
  token: z.string().min(10),
  platform: z.enum(['android', 'ios']),
});

export async function listNotifications(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user!.userId;
  const [notifications, unreadCount] = await Promise.all([
    prisma.notification.findMany({ where: { userId }, orderBy: { createdAt: 'desc' }, take: 50 }),
    prisma.notification.count({ where: { userId, readAt: null } }),
  ]);
  res.status(200).json({ notifications, unreadCount });
}

export async function markNotificationRead(req: AuthenticatedRequest, res: Response): Promise<void> {
  // updateMany scoped to the caller: someone else's id simply matches nothing.
  await prisma.notification.updateMany({
    where: { id: req.params.id, userId: req.user!.userId, readAt: null },
    data: { readAt: new Date() },
  });
  res.status(204).end();
}

export async function markAllNotificationsRead(req: AuthenticatedRequest, res: Response): Promise<void> {
  await prisma.notification.updateMany({
    where: { userId: req.user!.userId, readAt: null },
    data: { readAt: new Date() },
  });
  res.status(204).end();
}

// A token belongs to one user at a time: re-registering after a login on the
// same phone moves it to the new account.
export async function registerDevice(req: AuthenticatedRequest, res: Response): Promise<void> {
  const parsed = deviceSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten().fieldErrors });
    return;
  }
  const { token, platform } = parsed.data;
  await prisma.deviceToken.upsert({
    where: { token },
    create: { token, platform, userId: req.user!.userId },
    update: { userId: req.user!.userId, platform },
  });
  res.status(204).end();
}

export async function unregisterDevice(req: AuthenticatedRequest, res: Response): Promise<void> {
  const parsed = z.object({ token: z.string().min(10) }).safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: parsed.error.flatten().fieldErrors });
    return;
  }
  await prisma.deviceToken.deleteMany({ where: { token: parsed.data.token, userId: req.user!.userId } });
  res.status(204).end();
}
