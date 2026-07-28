import { prisma } from '../lib/prisma';
import { sendPasswordResetEmail } from './email.service';

const RESET_CODE_TTL_MINUTES = 5;

function generateCode(): string {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

export async function generatePasswordResetCode(email: string): Promise<{ code: string; sentEmail: boolean }> {
  const code = generateCode();
  const expiresAt = new Date(Date.now() + RESET_CODE_TTL_MINUTES * 60 * 1000);

  await prisma.passwordResetCode.create({ data: { email, code, expiresAt } });
  const sentEmail = await sendPasswordResetEmail(email, code);
  return { code, sentEmail };
}

export async function validatePasswordResetCode(email: string, code: string): Promise<boolean> {
  const reset = await prisma.passwordResetCode.findFirst({
    where: { email, code, used: false },
    orderBy: { createdAt: 'desc' },
  });

  if (!reset || reset.expiresAt < new Date()) {
    return false;
  }

  await prisma.passwordResetCode.update({ where: { id: reset.id }, data: { used: true } });
  return true;
}
