import { prisma } from '../lib/prisma';
import { sendSms } from './twilio.service';

const OTP_TTL_MINUTES = 5;

function generateCode(): string {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

export async function requestOtp(phone: string): Promise<void> {
  const code = generateCode();
  const expiresAt = new Date(Date.now() + OTP_TTL_MINUTES * 60 * 1000);

  await prisma.otpCode.create({ data: { phone, code, expiresAt } });
  await sendSms(phone, `Your ServLocal verification code is ${code}`);
}

export async function confirmOtp(phone: string, code: string): Promise<boolean> {
  const otp = await prisma.otpCode.findFirst({
    where: { phone, code, verified: false },
    orderBy: { createdAt: 'desc' },
  });

  if (!otp || otp.expiresAt < new Date()) {
    return false;
  }

  await prisma.otpCode.update({ where: { id: otp.id }, data: { verified: true } });
  return true;
}
