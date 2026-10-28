import { Response } from 'express';
import { Request } from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { authenticator } from 'otplib';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { env } from '../config/env';
import { signToken } from '../utils/jwt';
import { audit } from '../services/audit.service';

// Accept the neighbouring 30s step too, so clock drift or a slow request does not reject a valid code.
authenticator.options = { window: 1 };

const MAX_FAILED_ATTEMPTS = 5;
const LOCK_MS = 15 * 60 * 1000;
const ADMIN_TOKEN_TTL = '8h';
const STEP_TOKEN_TTL = '5m';

const loginSchema = z.object({ email: z.string().email(), password: z.string().min(1) });
const verifySchema = z.object({ stepToken: z.string().min(1), code: z.string().regex(/^\d{6}$/) });

// Same message for every credential failure so the response never says which part was wrong.
const BAD_CREDENTIALS = 'Invalid email or password';

async function registerFailure(adminId: string, failedAttempts: number): Promise<void> {
  const next = failedAttempts + 1;
  await prisma.admin.update({
    where: { id: adminId },
    data: next >= MAX_FAILED_ATTEMPTS
      ? { failedAttempts: 0, lockedUntil: new Date(Date.now() + LOCK_MS) }
      : { failedAttempts: next },
  });
}

function isLocked(lockedUntil: Date | null): boolean {
  return !!lockedUntil && lockedUntil.getTime() > Date.now();
}

// Step 1: password. Returns a short-lived token that is only good for step 2.
export async function adminLogin(req: Request, res: Response): Promise<void> {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  const admin = await prisma.admin.findUnique({ where: { email: parsed.data.email.toLowerCase() } });
  if (!admin || !admin.active) {
    // Burn the same bcrypt time as a real check.
    await bcrypt.compare(parsed.data.password, '$2a$10$invalidinvalidinvalidinvalidinvalidinvalidinvalidinvali');
    res.status(401).json({ error: BAD_CREDENTIALS });
    return;
  }
  if (isLocked(admin.lockedUntil)) {
    res.status(429).json({ error: 'Too many failed attempts. Try again later.' });
    return;
  }
  if (!(await bcrypt.compare(parsed.data.password, admin.passwordHash))) {
    await registerFailure(admin.id, admin.failedAttempts);
    res.status(401).json({ error: BAD_CREDENTIALS });
    return;
  }
  const stepToken = jwt.sign({ adminId: admin.id, purpose: 'admin-2fa' }, env.jwtSecret, { expiresIn: STEP_TOKEN_TTL });
  res.json({ stepToken });
}

// Step 2: authenticator code. Mints the real ADMIN session token.
export async function adminVerify2fa(req: Request, res: Response): Promise<void> {
  const parsed = verifySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input' });
    return;
  }
  let adminId: string;
  try {
    const claims = jwt.verify(parsed.data.stepToken, env.jwtSecret) as { adminId?: string; purpose?: string };
    if (claims.purpose !== 'admin-2fa' || !claims.adminId) throw new Error('wrong token');
    adminId = claims.adminId;
  } catch {
    res.status(401).json({ error: 'Login expired. Start again.' });
    return;
  }
  const admin = await prisma.admin.findUnique({ where: { id: adminId } });
  if (!admin || !admin.active) {
    res.status(401).json({ error: 'Login expired. Start again.' });
    return;
  }
  if (isLocked(admin.lockedUntil)) {
    res.status(429).json({ error: 'Too many failed attempts. Try again later.' });
    return;
  }
  const delta = authenticator.checkDelta(parsed.data.code, admin.totpSecret);
  if (delta === null) {
    await registerFailure(admin.id, admin.failedAttempts);
    res.status(401).json({ error: 'Invalid code' });
    return;
  }
  // A code is good once: claim its 30s step atomically so a replay (or a racing request) fails.
  const step = Math.floor(Date.now() / 30_000) + delta;
  const claimed = await prisma.admin.updateMany({
    where: { id: admin.id, OR: [{ lastTotpStep: null }, { lastTotpStep: { lt: step } }] },
    data: { lastTotpStep: step, failedAttempts: 0, lockedUntil: null, lastLoginAt: new Date() },
  });
  if (claimed.count === 0) {
    res.status(401).json({ error: 'Invalid code' });
    return;
  }
  await audit(admin.id, 'admin.login');
  res.json({
    token: signToken({ userId: admin.id, role: 'ADMIN' }, ADMIN_TOKEN_TTL),
    admin: { id: admin.id, email: admin.email, role: admin.role },
  });
}
