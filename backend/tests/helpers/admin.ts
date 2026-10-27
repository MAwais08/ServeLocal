import { prisma } from '../../src/lib/prisma';
import { signToken } from '../../src/utils/jwt';

// Admins live in their own table; a test admin is a row plus a token minted the way the 2FA step does.
export async function createTestAdmin(email = 'admin-test@example.com'): Promise<{ id: string; token: string }> {
  const admin = await prisma.admin.upsert({
    where: { email },
    update: { active: true, failedAttempts: 0, lockedUntil: null },
    create: { email, passwordHash: 'unused', totpSecret: 'JBSWY3DPEHPK3PXP' },
  });
  return { id: admin.id, token: signToken({ userId: admin.id, role: 'ADMIN' }, '1h') };
}
