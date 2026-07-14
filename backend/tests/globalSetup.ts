import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';
import { seedCategories } from '../prisma/seed';

dotenv.config();

export default async function globalSetup(): Promise<void> {
  const prisma = new PrismaClient();
  try {
    await seedCategories(prisma);
  } finally {
    await prisma.$disconnect();
  }
}
