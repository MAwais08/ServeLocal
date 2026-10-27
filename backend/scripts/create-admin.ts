// Usage: npx ts-node scripts/create-admin.ts <email> <password> [SUPER_ADMIN|MODERATOR]
// Prints the authenticator setup URI; add it to an authenticator app (or render as a QR code).
import bcrypt from 'bcryptjs';
import { authenticator } from 'otplib';
import { prisma } from '../src/lib/prisma';

async function main(): Promise<void> {
  const [email, password, role = 'SUPER_ADMIN'] = process.argv.slice(2);
  if (!email || !password || password.length < 12 || !['SUPER_ADMIN', 'MODERATOR'].includes(role)) {
    console.error('Usage: create-admin.ts <email> <password (12+ chars)> [SUPER_ADMIN|MODERATOR]');
    process.exit(1);
  }
  const totpSecret = authenticator.generateSecret();
  const admin = await prisma.admin.create({
    data: {
      email: email.toLowerCase(),
      passwordHash: await bcrypt.hash(password, 12),
      totpSecret,
      role: role as 'SUPER_ADMIN' | 'MODERATOR',
    },
  });
  console.log(`Created ${admin.role} ${admin.email}`);
  console.log(`Authenticator URI: ${authenticator.keyuri(admin.email, 'ServLocal Admin', totpSecret)}`);
}

main().finally(() => prisma.$disconnect());
