import * as process from 'node:process';
import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  const email = process.argv[2];
  if (email) {
    const updated = await prisma.worker.update({
      where: { email: email.trim() },
      data: { verificationStatus: 'APPROVED' },
    });
    console.log(`Worker ${updated.email} (${updated.fullName}) verification status is now APPROVED.`);
  } else {
    const result = await prisma.worker.updateMany({
      where: { verificationStatus: 'PENDING' },
      data: { verificationStatus: 'APPROVED' },
    });
    console.log(`Approved all ${result.count} pending workers.`);
  }
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
