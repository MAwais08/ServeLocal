import { Request, Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';
import { verifyFirebaseIdToken } from '../lib/firebase';

export async function getCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  const role = req.user?.role;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const client = await prisma.client.findUnique({ where: { id: userId } });
  const worker = client ? null : await prisma.worker.findUnique({ where: { id: userId } });

  const account = client || worker;
  if (!account) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  const userRole = role || (client ? 'CLIENT' : 'WORKER');

  res.status(200).json({
    id: account.id,
    email: account.email,
    fullName: account.fullName,
    phone: account.phone,
    phoneVerified: account.phoneVerified,
    location: account.location,
    role: userRole,
    avatarUrl: account.avatarUrl,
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

  let avatarUrl = url;
  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) {
    const updated = await prisma.client.update({ where: { id: userId }, data: { avatarUrl: url } });
    avatarUrl = updated.avatarUrl || url;
  } else {
    const updated = await prisma.worker.update({ where: { id: userId }, data: { avatarUrl: url } });
    avatarUrl = updated.avatarUrl || url;
  }

  res.status(200).json({ avatarUrl });
}

const updateCurrentUserSchema = z.object({
  fullName: z.string().min(2).optional(),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/).optional(),
  location: z.string().trim().max(200).optional(),
  firebaseIdToken: z.string().optional(),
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

  const { firebaseIdToken, ...rest } = parseResult.data;
  const data: { fullName?: string; phone?: string; location?: string; phoneVerified?: boolean } = { ...rest };

  if (firebaseIdToken) {
    if (!data.phone) {
      res.status(400).json({ error: 'phone is required when firebaseIdToken is provided' });
      return;
    }
    try {
      const decoded = await verifyFirebaseIdToken(firebaseIdToken);
      if (decoded.phone_number !== data.phone) {
        res.status(401).json({ error: 'Phone number does not match the verified Firebase token' });
        return;
      }
      data.phoneVerified = true;
    } catch (error) {
      res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
      return;
    }
  }

  const client = await prisma.client.findUnique({ where: { id: userId } });
  let updatedAccount;
  let userRole = 'CLIENT';

  if (client) {
    updatedAccount = await prisma.client.update({
      where: { id: userId },
      data,
    });
  } else {
    userRole = 'WORKER';
    updatedAccount = await prisma.worker.update({
      where: { id: userId },
      data,
    });
  }

  res.status(200).json({
    id: updatedAccount.id,
    email: updatedAccount.email,
    fullName: updatedAccount.fullName,
    phone: updatedAccount.phone,
    phoneVerified: updatedAccount.phoneVerified,
    location: updatedAccount.location,
    role: userRole,
    avatarUrl: updatedAccount.avatarUrl,
  });
}
