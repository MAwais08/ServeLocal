import { prisma } from '../src/lib/prisma';

describe('Prisma database connection', () => {
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('can create and fetch a client', async () => {
    const client = await prisma.client.create({
      data: {
        email: 'db-check@example.com',
        passwordHash: 'placeholder-hash',
        fullName: 'DB Check',
      },
    });

    const found = await prisma.client.findUnique({ where: { id: client.id } });
    expect(found?.email).toBe('db-check@example.com');

    await prisma.client.delete({ where: { id: client.id } });
  });
});
