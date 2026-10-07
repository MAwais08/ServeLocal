import { prisma } from '../src/lib/prisma';

describe('Prisma database connection', () => {
  const email = `db-check-${Date.now()}@example.com`;

  afterEach(async () => {
    await prisma.client.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('can create and fetch a client', async () => {
    const client = await prisma.client.create({
      data: {
        email,
        passwordHash: 'placeholder-hash',
        fullName: 'DB Check',
      },
    });

    const found = await prisma.client.findUnique({ where: { id: client.id } });
    expect(found?.email).toBe(email);
  });
});
