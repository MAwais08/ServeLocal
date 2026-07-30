import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { OAuth2Client } from 'google-auth-library';
import { prisma } from '../lib/prisma';
import { Prisma } from '@prisma/client';
import { signToken } from '../utils/jwt';
import { signupSchema, loginSchema } from '../validators/auth.validators';
import { z } from 'zod';
import { requestOtp, confirmOtp } from '../services/otp.service';
import { generatePasswordResetCode, validatePasswordResetCode } from '../services/password-reset.service';
import { verifyFirebaseIdToken } from '../lib/firebase';

export async function signup(req: Request, res: Response): Promise<void> {
  const parseResult = signupSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, fullName, phone, location, role } = parseResult.data;
  const targetRole = role === 'WORKER' ? 'WORKER' : 'CLIENT';

  if (targetRole === 'WORKER') {
    const existingWorkerEmail = await prisma.worker.findUnique({ where: { email } });
    if (existingWorkerEmail) {
      res.status(409).json({ error: 'A pro account with this email already exists' });
      return;
    }
    const existingWorkerPhone = await prisma.worker.findUnique({ where: { phone } });
    if (existingWorkerPhone) {
      res.status(409).json({ error: 'A pro account with this phone number already exists' });
      return;
    }
  } else {
    const existingClientEmail = await prisma.client.findUnique({ where: { email } });
    if (existingClientEmail) {
      res.status(409).json({ error: 'A client account with this email already exists' });
      return;
    }
    const existingClientPhone = await prisma.client.findUnique({ where: { phone } });
    if (existingClientPhone) {
      res.status(409).json({ error: 'A client account with this phone number already exists' });
      return;
    }
  }

  const passwordHash = await bcrypt.hash(password, 10);

  let userRecord: { id: string; email: string; fullName: string; phone: string | null; location: string | null; role: string; verificationStatus?: string | null; trade?: string | null };

  try {
    if (targetRole === 'WORKER') {
      let defaultCategory = await prisma.category.findFirst();
      if (!defaultCategory) {
        defaultCategory = await prisma.category.create({
          data: { name: 'General Plumbing', group: 'Home Improvement', icon: 'plumbing', sortOrder: 1, active: true },
        });
      }
      const worker = await prisma.worker.create({
        data: {
          email,
          passwordHash,
          fullName,
          phone,
          location: location ?? null,
          categoryId: defaultCategory.id,
          trade: 'General Service',
          visitFee: 0,
        },
      });
      userRecord = { id: worker.id, email: worker.email, fullName: worker.fullName, phone: worker.phone, location: worker.location, role: 'WORKER', verificationStatus: worker.verificationStatus, trade: worker.trade };
    } else {
      const client = await prisma.client.create({
        data: {
          email,
          passwordHash,
          fullName,
          phone,
          location: location ?? null,
        },
      });
      userRecord = { id: client.id, email: client.email, fullName: client.fullName, phone: client.phone, location: client.location, role: 'CLIENT' };
    }
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'An account with this email or phone number already exists' });
      return;
    }
    throw error;
  }

  try {
    await requestOtp(phone);
  } catch (otpError) {
    console.warn('Failed to send OTP during signup:', otpError);
  }

  const token = signToken({ userId: userRecord.id, role: userRecord.role });

  res.status(201).json({
    token,
    user: userRecord,
  });
}

const checkAvailabilitySchema = z.object({
  email: z.string().email().optional(),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)').optional(),
  role: z.string().optional(),
});

export async function checkAvailability(req: Request, res: Response): Promise<void> {
  const parseResult = checkAvailabilitySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, phone, role } = parseResult.data;
  const isWorkerTarget = (role === 'WORKER' || role === 'pro');
  const isClientTarget = (role === 'CLIENT' || role === 'client');

  if (email) {
    if (isWorkerTarget) {
      const existingWorker = await prisma.worker.findUnique({ where: { email } });
      if (existingWorker) {
        res.status(409).json({ error: 'A pro account with this email already exists' });
        return;
      }
    } else if (isClientTarget) {
      const existingClient = await prisma.client.findUnique({ where: { email } });
      if (existingClient) {
        res.status(409).json({ error: 'A client account with this email already exists' });
        return;
      }
    } else {
      const existingClient = await prisma.client.findUnique({ where: { email } });
      const existingWorker = await prisma.worker.findUnique({ where: { email } });
      if (existingClient || existingWorker) {
        res.status(409).json({ error: 'An account with this email already exists' });
        return;
      }
    }
  }

  if (phone) {
    if (isWorkerTarget) {
      const existingWorker = await prisma.worker.findUnique({ where: { phone } });
      if (existingWorker) {
        res.status(409).json({ error: 'A pro account with this phone number already exists' });
        return;
      }
    } else if (isClientTarget) {
      const existingClient = await prisma.client.findUnique({ where: { phone } });
      if (existingClient) {
        res.status(409).json({ error: 'A client account with this phone number already exists' });
        return;
      }
    } else {
      const existingClient = await prisma.client.findUnique({ where: { phone } });
      const existingWorker = await prisma.worker.findUnique({ where: { phone } });
      if (existingClient || existingWorker) {
        res.status(409).json({ error: 'An account with this phone number already exists' });
        return;
      }
    }
  }

  res.status(200).json({ available: true });
}

export async function login(req: Request, res: Response): Promise<void> {
  const parseResult = loginSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, role: requestedRole } = parseResult.data;
  const isWorkerRequested = (requestedRole === 'WORKER' || requestedRole === 'pro');
  const isClientRequested = (requestedRole === 'CLIENT' || requestedRole === 'client');

  let client: any = null;
  let worker: any = null;

  if (isWorkerRequested) {
    worker = await prisma.worker.findUnique({ where: { email } });
    if (!worker) {
      res.status(401).json({ error: 'No pro account found with this email. Switch to "I need help" or register as a pro.' });
      return;
    }
  } else if (isClientRequested) {
    client = await prisma.client.findUnique({ where: { email } });
    if (!client) {
      res.status(401).json({ error: 'No client account found with this email. Switch to "I\'m a pro" or create a client account.' });
      return;
    }
  } else {
    client = await prisma.client.findUnique({ where: { email } });
    worker = client ? null : await prisma.worker.findUnique({ where: { email } });
  }

  const account = client || worker;
  const role = client ? 'CLIENT' : 'WORKER';

  if (!account) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const passwordMatches = await bcrypt.compare(password, account.passwordHash);
  if (!passwordMatches) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  if (account.suspended) {
    res.status(403).json({ error: 'This account has been suspended' });
    return;
  }

  const token = signToken({ userId: account.id, role });

  res.status(200).json({
    token,
    user: {
      id: account.id,
      email: account.email,
      fullName: account.fullName,
      phone: account.phone,
      location: account.location,
      role,
      verificationStatus: worker ? worker.verificationStatus : undefined,
      trade: worker ? worker.trade : undefined,
    },
  });
}

const phoneSchema = z.object({ phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)') });

export async function sendOtp(req: Request, res: Response): Promise<void> {
  const parseResult = phoneSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  await requestOtp(parseResult.data.phone);
  res.status(200).json({ message: 'Verification code sent' });
}

const verifyOtpSchema = z.object({ phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)'), code: z.string().length(6) });

export async function verifyOtp(req: Request, res: Response): Promise<void> {
  const parseResult = verifyOtpSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { phone, code } = parseResult.data;
  const isValid = await confirmOtp(phone, code);

  if (!isValid) {
    res.status(400).json({ error: 'Invalid or expired code' });
    return;
  }

  await prisma.client.updateMany({ where: { phone }, data: { phoneVerified: true } });
  await prisma.worker.updateMany({ where: { phone }, data: { phoneVerified: true } });

  res.status(200).json({ message: 'Phone verified' });
}

const passwordResetRequestSchema = z.object({ email: z.string().email() });

export async function requestPasswordReset(req: Request, res: Response): Promise<void> {
  const parseResult = passwordResetRequestSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email } = parseResult.data;
  const client = await prisma.client.findUnique({ where: { email } });
  const worker = client ? null : await prisma.worker.findUnique({ where: { email } });
  const user = client || worker;

  let resultInfo: { code: string; sentEmail: boolean } | null = null;
  if (user) {
    resultInfo = await generatePasswordResetCode(email);
  }

  res.status(200).json({
    message: 'If that email exists, a reset code has been sent',
    codeSent: resultInfo?.sentEmail ?? false,
    devCode: resultInfo?.sentEmail ? undefined : resultInfo?.code,
  });
}

const passwordResetConfirmSchema = z.object({
  email: z.string().email(),
  code: z.string().length(6),
  newPassword: z.string().min(8, 'Password must be at least 8 characters'),
});

export async function confirmPasswordReset(req: Request, res: Response): Promise<void> {
  const parseResult = passwordResetConfirmSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, code, newPassword } = parseResult.data;
  const isValid = await validatePasswordResetCode(email, code);

  if (!isValid) {
    res.status(400).json({ error: 'Invalid or expired code' });
    return;
  }

  const passwordHash = await bcrypt.hash(newPassword, 10);
  await prisma.client.updateMany({ where: { email }, data: { passwordHash } });
  await prisma.worker.updateMany({ where: { email }, data: { passwordHash } });

  res.status(200).json({ message: 'Password updated' });
}

export async function verifyFirebaseTokenHandler(req: Request, res: Response): Promise<void> {
  const { idToken } = req.body;
  if (!idToken || typeof idToken !== 'string') {
    res.status(400).json({ error: 'idToken string is required' });
    return;
  }
  try {
    const decoded = await verifyFirebaseIdToken(idToken);
    res.status(200).json({
      success: true,
      phone: decoded.phone_number || '',
      message: 'Phone verified successfully',
    });
  } catch (error) {
    res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
  }
}

const googleOAuthClient = new OAuth2Client();

interface GoogleProfile {
  email: string;
  name?: string;
  picture?: string;
}

// Native Android/iOS send an idToken (verified offline against Google's signing keys).
// google_sign_in_web's imperative signIn() can't reliably produce an idToken on web
// (see google_sign_in_web's own signIn() doc comment), so web sends an OAuth accessToken
// instead, verified by asking Google's own userinfo endpoint who it belongs to.
async function resolveGoogleProfile(idToken?: string, accessToken?: string): Promise<GoogleProfile> {
  if (idToken) {
    const ticket = await googleOAuthClient.verifyIdToken({
      idToken,
      audience: process.env.GOOGLE_CLIENT_ID || undefined,
    });
    const payload = ticket.getPayload();
    if (!payload || !payload.email) {
      throw new Error('Invalid Google token payload');
    }
    return { email: payload.email, name: payload.name, picture: payload.picture };
  }

  const response = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!response.ok) {
    throw new Error('Invalid Google access token');
  }
  const data = (await response.json()) as { email?: string; name?: string; picture?: string };
  if (!data.email) {
    throw new Error('Invalid Google userinfo response');
  }
  return { email: data.email, name: data.name, picture: data.picture };
}

export async function googleAuth(req: Request, res: Response): Promise<void> {
  const { idToken, accessToken, role } = req.body;
  const hasIdToken = typeof idToken === 'string' && idToken.length > 0;
  const hasAccessToken = typeof accessToken === 'string' && accessToken.length > 0;
  if (!hasIdToken && !hasAccessToken) {
    res.status(400).json({ error: 'idToken or accessToken string is required' });
    return;
  }

  try {
    const { email, name, picture } = await resolveGoogleProfile(
      hasIdToken ? idToken : undefined,
      hasAccessToken ? accessToken : undefined,
    );

    const fullName = name || email.split('@')[0];
    const avatarUrl = picture || null;
    const targetRole = (role === 'WORKER' || role === 'pro') ? 'WORKER' : 'CLIENT';

    let existingClient = await prisma.client.findUnique({ where: { email } });
    let existingWorker = await prisma.worker.findUnique({ where: { email } });

    let userRecord: { id: string; email: string; fullName: string; phone: string | null; location: string | null; role: string; avatarUrl?: string | null; verificationStatus?: string | null; trade?: string | null };

    if (existingClient) {
      if (avatarUrl && !existingClient.avatarUrl) {
        existingClient = await prisma.client.update({ where: { id: existingClient.id }, data: { avatarUrl } });
      }
      userRecord = { id: existingClient.id, email: existingClient.email, fullName: existingClient.fullName, phone: existingClient.phone, location: existingClient.location, avatarUrl: existingClient.avatarUrl, role: 'CLIENT' };
    } else if (existingWorker) {
      if (avatarUrl && !existingWorker.avatarUrl) {
        existingWorker = await prisma.worker.update({ where: { id: existingWorker.id }, data: { avatarUrl } });
      }
      userRecord = { id: existingWorker.id, email: existingWorker.email, fullName: existingWorker.fullName, phone: existingWorker.phone, location: existingWorker.location, avatarUrl: existingWorker.avatarUrl, role: 'WORKER', verificationStatus: existingWorker.verificationStatus, trade: existingWorker.trade };
    } else {
      if (targetRole === 'WORKER') {
        let defaultCategory = await prisma.category.findFirst();
        if (!defaultCategory) {
          defaultCategory = await prisma.category.create({
            data: { name: 'General Service', group: 'General', icon: 'work', sortOrder: 1, active: true },
          });
        }
        const newWorker = await prisma.worker.create({
          data: {
            email,
            passwordHash: '',
            fullName,
            avatarUrl,
            categoryId: defaultCategory.id,
            trade: 'General Service',
            visitFee: 0,
          },
        });
        userRecord = { id: newWorker.id, email: newWorker.email, fullName: newWorker.fullName, phone: newWorker.phone, location: newWorker.location, avatarUrl: newWorker.avatarUrl, role: 'WORKER', verificationStatus: newWorker.verificationStatus, trade: newWorker.trade };
      } else {
        const newClient = await prisma.client.create({
          data: {
            email,
            passwordHash: '',
            fullName,
            avatarUrl,
          },
        });
        userRecord = { id: newClient.id, email: newClient.email, fullName: newClient.fullName, phone: newClient.phone, location: newClient.location, avatarUrl: newClient.avatarUrl, role: 'CLIENT' };
      }
    }

    const token = signToken({ userId: userRecord.id, role: userRecord.role });
    res.status(200).json({ token, user: userRecord });
  } catch (error: any) {
    res.status(401).json({ error: error?.message || 'Failed to authenticate with Google' });
  }
}
