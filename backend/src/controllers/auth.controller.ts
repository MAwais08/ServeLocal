import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { prisma } from '../lib/prisma';
import { Prisma } from '@prisma/client';
import { signToken } from '../utils/jwt';
import { signupSchema, loginSchema } from '../validators/auth.validators';
import { z } from 'zod';
import { requestOtp, confirmOtp } from '../services/otp.service';
import { generatePasswordResetCode, validatePasswordResetCode } from '../services/password-reset.service';

export async function signup(req: Request, res: Response): Promise<void> {
  const parseResult = signupSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, fullName, phone } = parseResult.data;

  const existingEmail = await prisma.user.findUnique({ where: { email } });
  if (existingEmail) {
    res.status(409).json({ error: 'An account with this email already exists' });
    return;
  }

  const existingPhone = await prisma.user.findUnique({ where: { phone } });
  if (existingPhone) {
    res.status(409).json({ error: 'An account with this phone number already exists' });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);

  let user;
  try {
    user = await prisma.user.create({
      data: { email, passwordHash, fullName, phone },
    });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'An account with this email or phone number already exists' });
      return;
    }
    throw error;
  }

  await requestOtp(phone);

  const token = signToken({ userId: user.id, role: user.role });

  res.status(201).json({
    token,
    user: { id: user.id, email: user.email, fullName: user.fullName, phone: user.phone, role: user.role },
  });
}

export async function login(req: Request, res: Response): Promise<void> {
  const parseResult = loginSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password } = parseResult.data;

  const user = await prisma.user.findUnique({ where: { email } });
  if (!user) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const passwordMatches = await bcrypt.compare(password, user.passwordHash);
  if (!passwordMatches) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  if (user.suspended) {
    res.status(403).json({ error: 'This account has been suspended' });
    return;
  }

  const token = signToken({ userId: user.id, role: user.role });

  res.status(200).json({
    token,
    user: { id: user.id, email: user.email, fullName: user.fullName, role: user.role },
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

  await prisma.user.updateMany({ where: { phone }, data: { phoneVerified: true } });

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
  const user = await prisma.user.findUnique({ where: { email } });
  if (user) {
    await generatePasswordResetCode(email);
  }

  res.status(200).json({ message: 'If that email exists, a reset code has been sent' });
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
  await prisma.user.updateMany({ where: { email }, data: { passwordHash } });

  res.status(200).json({ message: 'Password updated' });
}
