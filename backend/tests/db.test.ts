import { prisma } from '../src/lib/prisma';

describe('Prisma database connection', () => {
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('can create and fetch a user', async () => {
    const user = await prisma.user.create({
      data: {
        email: 'db-check@example.com',
        passwordHash: 'placeholder-hash',
        fullName: 'DB Check',
      },
    });

    const found = await prisma.user.findUnique({ where: { id: user.id } });
    expect(found?.email).toBe('db-check@example.com');

    await prisma.user.delete({ where: { id: user.id } });
  });
});
