import { z } from 'zod';

export const signupSchema = z.object({
  email: z.string().email(),
  password: z.string().min(8, 'Password must be at least 8 characters'),
  fullName: z.string().min(2, 'Full name is required'),
  phone: z.string().regex(/^\+[1-9]\d{1,14}$/, 'Phone must be in E.164 format (e.g. +15555550123)'),
  location: z.string().trim().max(200).optional(),
  role: z.enum(['CLIENT', 'WORKER']).optional(),
  firebaseIdToken: z.string().optional(),
  otpCode: z.string().length(6).optional(),
});

export type SignupInput = z.infer<typeof signupSchema>;

export const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1, 'Password is required'),
  role: z.string().optional(),
});

export type LoginInput = z.infer<typeof loginSchema>;
