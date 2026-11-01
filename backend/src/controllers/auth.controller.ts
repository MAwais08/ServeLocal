import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { OAuth2Client } from 'google-auth-library';
import { prisma } from '../lib/prisma';
import { env } from '../config/env';
import { Prisma } from '@prisma/client';
import { signToken } from '../utils/jwt';
import { signupSchema, loginSchema } from '../validators/auth.validators';
import { z } from 'zod';
import { requestOtp, confirmOtp } from '../services/otp.service';
import { generatePasswordResetCode, validatePasswordResetCode } from '../services/password-reset.service';
import { verifyFirebaseIdToken } from '../lib/firebase';

// How long a completed /auth/verify-otp confirmation stays usable as proof
// during signup — mirrors OTP_ATTACH_MAX_AGE_MS in users.controller.ts.
const OTP_SIGNUP_MAX_AGE_MS = 15 * 60 * 1000;

export async function signup(req: Request, res: Response): Promise<void> {
  const parseResult = signupSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, fullName, phone, location, role, firebaseIdToken, otpCode } = parseResult.data;
  const targetRole = role === 'WORKER' ? 'WORKER' : 'CLIENT';

  // One account per email/phone across BOTH tables — an existing account in
  // either table blocks a new signup, regardless of which role is requested.
  const [existingEmailClient, existingEmailWorker] = await Promise.all([
    prisma.client.findUnique({ where: { email } }),
    prisma.worker.findUnique({ where: { email } }),
  ]);
  if (existingEmailClient || existingEmailWorker) {
    res.status(409).json({ error: 'An account with this email already exists. Sign in instead.' });
    return;
  }
  const [existingPhoneClient, existingPhoneWorker] = await Promise.all([
    prisma.client.findUnique({ where: { phone } }),
    prisma.worker.findUnique({ where: { phone } }),
  ]);
  if (existingPhoneClient || existingPhoneWorker) {
    res.status(409).json({ error: 'An account with this phone number already exists. Sign in instead.' });
    return;
  }

  // Closes the old trust gap: a bare phone string used to be accepted at
  // face value here. Now either a Firebase ID token (verified server-side,
  // must match the submitted phone) or an already-confirmed backend OTP
  // (see /auth/verify-otp) proves the phone was actually reached — same
  // pattern as the social "attach phone" path in users.controller.ts.
  let phoneVerified = false;
  if (firebaseIdToken) {
    try {
      const decoded = await verifyFirebaseIdToken(firebaseIdToken);
      if (decoded.phone_number !== phone) {
        res.status(401).json({ error: 'Phone number does not match the verified Firebase token' });
        return;
      }
      phoneVerified = true;
    } catch (error) {
      res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
      return;
    }
  } else if (otpCode) {
    const verifiedOtp = await prisma.otpCode.findFirst({
      where: { phone, code: otpCode, verified: true },
      orderBy: { createdAt: 'desc' },
    });
    if (verifiedOtp && Date.now() - verifiedOtp.createdAt.getTime() <= OTP_SIGNUP_MAX_AGE_MS) {
      phoneVerified = true;
    }
  }

  const passwordHash = await bcrypt.hash(password, 10);

  let userRecord: { id: string; email: string; fullName: string; phone: string | null; location: string | null; role: string; verificationStatus?: string | null; trade?: string | null };

  try {
    if (targetRole === 'WORKER') {
      let defaultCategory = await prisma.category.findFirst({ where: { active: true }, orderBy: { sortOrder: 'asc' } });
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
          phoneVerified,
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
          phoneVerified,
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

  if (!phoneVerified) {
    try {
      await requestOtp(phone);
    } catch (otpError) {
      console.warn('Failed to send OTP during signup:', otpError);
    }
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

  const { email, phone } = parseResult.data;

  // One account per email/phone across BOTH tables — the requested role no
  // longer narrows which table gets checked, an existing account in either
  // table blocks the new signup.
  if (email) {
    const [existingClient, existingWorker] = await Promise.all([
      prisma.client.findUnique({ where: { email } }),
      prisma.worker.findUnique({ where: { email } }),
    ]);
    if (existingClient || existingWorker) {
      res.status(409).json({ error: 'An account with this email already exists. Sign in instead.' });
      return;
    }
  }

  if (phone) {
    const [existingClient, existingWorker] = await Promise.all([
      prisma.client.findUnique({ where: { phone } }),
      prisma.worker.findUnique({ where: { phone } }),
    ]);
    if (existingClient || existingWorker) {
      res.status(409).json({ error: 'An account with this phone number already exists. Sign in instead.' });
      return;
    }
  }

  res.status(200).json({ available: true });
}

function issueLoginToken(res: Response, account: any, role: 'CLIENT' | 'WORKER', status = 200): void {
  if (account.suspended) {
    res.status(403).json({ error: 'This account has been suspended' });
    return;
  }

  const token = signToken({ userId: account.id, role });
  res.status(status).json({
    token,
    user: {
      id: account.id,
      email: account.email,
      fullName: account.fullName,
      phone: account.phone,
      location: account.location,
      role,
      verificationStatus: role === 'WORKER' ? account.verificationStatus : undefined,
      trade: role === 'WORKER' ? account.trade : undefined,
    },
  });
}

export async function login(req: Request, res: Response): Promise<void> {
  const parseResult = loginSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email: rawEmail, password, role: requestedRole } = parseResult.data;
  const email = rawEmail.toLowerCase().trim();
  const isWorkerRequested = (requestedRole === 'WORKER' || requestedRole === 'pro');
  const isClientRequested = (requestedRole === 'CLIENT' || requestedRole === 'client');

  // An explicit role means this is the chooser's resubmit (or any future
  // caller that already knows which table) — go straight to that table.
  if (isWorkerRequested || isClientRequested) {
    const account = isWorkerRequested
      ? await prisma.worker.findUnique({ where: { email } })
      : await prisma.client.findUnique({ where: { email } });
    // An account Firebase owns (firebaseUid set) can't be signed into with the
    // legacy bcrypt hash — that hash goes stale the moment the password is
    // changed in Firebase, and honouring it would let an old password back in.
    if (!account || account.firebaseUid || !(await bcrypt.compare(password, account.passwordHash))) {
      res.status(401).json({ error: 'Invalid email or password' });
      return;
    }
    issueLoginToken(res, account, isWorkerRequested ? 'WORKER' : 'CLIENT');
    return;
  }

  // The single sign-in screen sends no role — search both tables.
  const [client, worker] = await Promise.all([
    prisma.client.findUnique({ where: { email } }),
    prisma.worker.findUnique({ where: { email } }),
  ]);

  if (!client && !worker) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  // Accounts Firebase owns are excluded — see the explicit-role branch above.
  const clientMatches = client && !client.firebaseUid ? await bcrypt.compare(password, client.passwordHash) : false;
  const workerMatches = worker && !worker.firebaseUid ? await bcrypt.compare(password, worker.passwordHash) : false;

  if (clientMatches && workerMatches) {
    // Same email + password work for both a client and a worker row — let
    // the app ask which account the person meant instead of silently
    // picking one.
    res.status(200).json({ needsRoleChoice: true });
    return;
  }
  if (clientMatches) {
    issueLoginToken(res, client, 'CLIENT');
    return;
  }
  if (workerMatches) {
    issueLoginToken(res, worker, 'WORKER');
    return;
  }

  res.status(401).json({ error: 'Invalid email or password' });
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
    // Returning the code is a dev convenience only; in production it would let anyone reset any account.
    devCode: env.enableDevShortcuts && !resultInfo?.sentEmail ? resultInfo?.code : undefined,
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
    const hasRole = role === 'WORKER' || role === 'pro' || role === 'CLIENT' || role === 'client';
    const targetRole = (role === 'WORKER' || role === 'pro') ? 'WORKER' : 'CLIENT';

    let existingClient = await prisma.client.findUnique({ where: { email } });
    let existingWorker = await prisma.worker.findUnique({ where: { email } });

    // Brand-new email, no role told us which table to create in yet — the
    // mobile app opens the role picker and resends this same token with a
    // role once the person answers.
    if (!existingClient && !existingWorker && !hasRole) {
      res.status(200).json({ needsRole: true, email, fullName });
      return;
    }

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
        let defaultCategory = await prisma.category.findFirst({ where: { active: true }, orderBy: { sortOrder: 'asc' } });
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

// ---------------------------------------------------------------------------
// Firebase-native auth. Firebase proves WHO the caller is (email/password,
// Google, or phone — all handled client-side by the Firebase SDK); this
// backend then looks up (or creates) the matching Client/Worker profile and
// mints the same backend JWT every other route already trusts (requireAuth).
// ---------------------------------------------------------------------------

const firebaseLoginSchema = z.object({ idToken: z.string().min(1) });

async function findAccountsByFirebaseUid(uid: string) {
  const [client, worker] = await Promise.all([
    prisma.client.findUnique({ where: { firebaseUid: uid } }),
    prisma.worker.findUnique({ where: { firebaseUid: uid } }),
  ]);
  return { client, worker };
}

export async function firebaseLogin(req: Request, res: Response): Promise<void> {
  const parseResult = firebaseLoginSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  let decoded;
  try {
    decoded = await verifyFirebaseIdToken(parseResult.data.idToken);
  } catch {
    res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
    return;
  }

  const { client, worker } = await findAccountsByFirebaseUid(decoded.uid);
  if (client) {
    issueLoginToken(res, client, 'CLIENT');
    return;
  }
  if (worker) {
    issueLoginToken(res, worker, 'WORKER');
    return;
  }

  // A valid Firebase identity with no ServLocal profile yet (a brand-new
  // Google user, or a signup interrupted before complete-profile) — the app
  // opens the role picker, then calls complete-profile with this same token.
  res.status(200).json({
    needsProfile: true,
    email: decoded.email ?? null,
    fullName: decoded.name ?? null,
  });
}

const completeProfileSchema = z.object({
  idToken: z.string().min(1),
  role: z.enum(['CLIENT', 'WORKER']),
  fullName: z.string().trim().min(2).optional(),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)').optional(),
  location: z.string().trim().max(200).optional(),
});

export async function completeProfile(req: Request, res: Response): Promise<void> {
  const parseResult = completeProfileSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }
  const { idToken, role, fullName, phone: submittedPhone, location } = parseResult.data;

  let decoded;
  try {
    decoded = await verifyFirebaseIdToken(idToken);
  } catch {
    res.status(401).json({ error: 'Invalid or expired Firebase ID token' });
    return;
  }

  // Accounts are keyed by email — a phone-only Firebase identity has to add an
  // email (or sign in with Google) before it can get a profile.
  const email = decoded.email;
  if (!email) {
    res.status(400).json({ error: 'This sign-in has no email address. Sign up with email or Google first.' });
    return;
  }

  const { client: existingClient, worker: existingWorker } = await findAccountsByFirebaseUid(decoded.uid);
  if (existingClient || existingWorker) {
    res.status(409).json({ error: 'A profile already exists for this account. Sign in instead.' });
    return;
  }

  const [emailClient, emailWorker] = await Promise.all([
    prisma.client.findUnique({ where: { email } }),
    prisma.worker.findUnique({ where: { email } }),
  ]);
  if (emailClient || emailWorker) {
    res.status(409).json({ error: 'An account with this email already exists. Sign in instead.' });
    return;
  }

  // The phone number is only ever trusted from the verified Firebase token —
  // a phone the caller merely typed in is rejected rather than silently stored
  // unverified.
  const verifiedPhone = decoded.phone_number ?? null;
  if (submittedPhone && submittedPhone !== verifiedPhone) {
    res
      .status(verifiedPhone ? 401 : 400)
      .json({ error: verifiedPhone ? 'Phone number does not match the verified Firebase token' : 'Verify your phone number before submitting it' });
    return;
  }
  if (verifiedPhone) {
    const [phoneClient, phoneWorker] = await Promise.all([
      prisma.client.findUnique({ where: { phone: verifiedPhone } }),
      prisma.worker.findUnique({ where: { phone: verifiedPhone } }),
    ]);
    if (phoneClient || phoneWorker) {
      res.status(409).json({ error: 'An account with this phone number already exists. Sign in instead.' });
      return;
    }
  }

  const displayName = fullName ?? decoded.name ?? email.split('@')[0];
  const avatarUrl = decoded.picture ?? null;

  try {
    if (role === 'WORKER') {
      let defaultCategory = await prisma.category.findFirst({ where: { active: true }, orderBy: { sortOrder: 'asc' } });
      if (!defaultCategory) {
        defaultCategory = await prisma.category.create({
          data: { name: 'General Service', group: 'General', icon: 'work', sortOrder: 1, active: true },
        });
      }
      const worker = await prisma.worker.create({
        data: {
          firebaseUid: decoded.uid,
          email,
          passwordHash: '',
          fullName: displayName,
          phone: verifiedPhone,
          phoneVerified: verifiedPhone !== null,
          avatarUrl,
          location: location ?? null,
          categoryId: defaultCategory.id,
          trade: 'General Service',
          visitFee: 0,
        },
      });
      issueLoginToken(res, worker, 'WORKER', 201);
    } else {
      const client = await prisma.client.create({
        data: {
          firebaseUid: decoded.uid,
          email,
          passwordHash: '',
          fullName: displayName,
          phone: verifiedPhone,
          phoneVerified: verifiedPhone !== null,
          avatarUrl,
          location: location ?? null,
        },
      });
      issueLoginToken(res, client, 'CLIENT', 201);
    }
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'An account with this email or phone number already exists' });
      return;
    }
    throw error;
  }
}
