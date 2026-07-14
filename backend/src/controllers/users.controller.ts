import { Request, Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';

export async function getCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  res.status(200).json({
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone,
    phoneVerified: user.phoneVerified,
    location: user.location,
    role: user.role,
    avatarUrl: user.avatarUrl,
  });
}

export async function uploadAvatar(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as Request & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const url = await uploadBuffer(file.buffer, 'avatars');

  const user = await prisma.user.update({
    where: { id: userId },
    data: { avatarUrl: url },
  });

  res.status(200).json({ avatarUrl: user.avatarUrl });
}

const updateCurrentUserSchema = z.object({
  location: z.string().trim().min(1).max(200),
});

export async function updateCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = updateCurrentUserSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const user = await prisma.user.update({
    where: { id: userId },
    data: { location: parseResult.data.location },
  });

  res.status(200).json({
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone,
    phoneVerified: user.phoneVerified,
    location: user.location,
    role: user.role,
    avatarUrl: user.avatarUrl,
  });
}
