import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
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
    verificationStatus: worker ? worker.verificationStatus : undefined,
    trade: worker ? worker.trade : undefined,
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

  let url: string;
  try {
    url = await uploadBuffer(file.buffer, 'avatars');
  } catch (error) {
    res.status(500).json({ error: 'Failed to upload avatar' });
    return;
  }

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
  otpCode: z.string().length(6).optional(),
});

// How long a completed /auth/verify-otp confirmation stays usable as proof when
// attaching that phone number here — generous enough to cover the round trip
// from confirming the code to this call, bounded so an old code can't be replayed.
const OTP_ATTACH_MAX_AGE_MS = 15 * 60 * 1000;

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

  const { firebaseIdToken, otpCode, ...rest } = parseResult.data;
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
  } else if (data.phone) {
    // No Firebase token — this is the custom-backend-OTP path (see otp.service.ts).
    // Require proof that this exact phone+code was actually confirmed via
    // /auth/verify-otp rather than trusting a bare phone string, otherwise any
    // authenticated client could attach an arbitrary, unowned phone number here.
    if (!otpCode) {
      res.status(400).json({ error: 'otpCode is required to change phone number' });
      return;
    }
    const verifiedOtp = await prisma.otpCode.findFirst({
      where: { phone: data.phone, code: otpCode, verified: true },
      orderBy: { createdAt: 'desc' },
    });
    if (!verifiedOtp || Date.now() - verifiedOtp.createdAt.getTime() > OTP_ATTACH_MAX_AGE_MS) {
      res.status(401).json({ error: 'Phone number has not been verified' });
      return;
    }
    data.phoneVerified = true;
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
    verificationStatus: !client ? (updatedAccount as any).verificationStatus : undefined,
    trade: !client ? (updatedAccount as any).trade : undefined,
  });
}

// min(8) mirrors the mobile-side Validators.password rule (lib/utils/validators.dart)
// so a password the app already accepted client-side never bounces here.
const changePasswordSchema = z.object({
  currentPassword: z.string(),
  newPassword: z.string().min(8),
});

export async function changePassword(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  const role = req.user?.role;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = changePasswordSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { currentPassword, newPassword } = parseResult.data;

  // Client and Worker are separate tables with no shared parent — pick the one
  // the JWT's role points at, same branching shape as getCurrentUser above.
  const account =
    role === 'WORKER'
      ? await prisma.worker.findUnique({ where: { id: userId } })
      : await prisma.client.findUnique({ where: { id: userId } });

  if (!account) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  const currentMatches = await bcrypt.compare(currentPassword, account.passwordHash);
  if (!currentMatches) {
    // An auth failure, not a validation error — the request was well-formed.
    res.status(401).json({ error: 'Current password is incorrect' });
    return;
  }

  const passwordHash = await bcrypt.hash(newPassword, 10);
  if (role === 'WORKER') {
    await prisma.worker.update({ where: { id: userId }, data: { passwordHash } });
  } else {
    await prisma.client.update({ where: { id: userId }, data: { passwordHash } });
  }

  // No body — never echo a credential (or its hash) back to the caller.
  res.status(200).end();
}
