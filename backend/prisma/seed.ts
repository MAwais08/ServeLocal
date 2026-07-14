import { PrismaClient } from '@prisma/client';

const CATEGORIES: Array<{ name: string; group: string; icon: string; sortOrder: number }> = [
  { name: 'Plumbing', group: 'Home Repair', icon: '🔧', sortOrder: 0 },
  { name: 'Electrical', group: 'Home Repair', icon: '⚡', sortOrder: 1 },
  { name: 'Carpentry', group: 'Home Repair', icon: '🪚', sortOrder: 2 },
  { name: 'AC Repair', group: 'Home Repair', icon: '❄️', sortOrder: 3 },
  { name: 'Painting', group: 'Home Repair', icon: '🎨', sortOrder: 4 },
  { name: 'Cleaning', group: 'Home Care', icon: '🧴', sortOrder: 5 },
  { name: 'Lawn Care', group: 'Home Care', icon: '🌿', sortOrder: 6 },
  { name: 'Pest Control', group: 'Home Care', icon: '🐜', sortOrder: 7 },
  { name: 'Moving', group: 'Home Care', icon: '📦', sortOrder: 8 },
  { name: 'Pet Grooming', group: 'Personal & Auto', icon: '🐩', sortOrder: 9 },
  { name: 'Car Mechanic', group: 'Personal & Auto', icon: '🚗', sortOrder: 10 },
  { name: 'Tutoring', group: 'Learning', icon: '📚', sortOrder: 11 },
];

export async function seedCategories(prisma: PrismaClient): Promise<void> {
  for (const category of CATEGORIES) {
    await prisma.category.upsert({
      where: { name: category.name },
      update: category,
      create: category,
    });
  }
  console.log(`Seeded ${CATEGORIES.length} categories.`);
}

async function main(): Promise<void> {
  const prisma = new PrismaClient();
  try {
    await seedCategories(prisma);
  } finally {
    await prisma.$disconnect();
  }
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
