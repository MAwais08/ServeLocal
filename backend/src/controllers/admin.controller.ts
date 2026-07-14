import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

// Admin-only select. Deliberately includes govIdUrl/insuranceDocUrl -- the
// PUBLIC_WORKER_SELECT allowlist in workers.controller.ts exists to protect
// unauthenticated endpoints and must never be reused or weakened for this.
const ADMIN_WORKER_VERIFICATION_SELECT = {
  id: true,
  userId: true,
  trade: true,
  verificationStatus: true,
  govIdUrl: true,
  insuranceDocUrl: true,
  createdAt: true,
  user: { select: { fullName: true, email: true } },
  category: { select: { name: true } },
} as const;

export async function listWorkerVerifications(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status =
    statusParam === 'UNSUBMITTED' ||
    statusParam === 'PENDING' ||
    statusParam === 'APPROVED' ||
    statusParam === 'REJECTED'
      ? statusParam
      : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const [workers, counts] = await Promise.all([
    prisma.workerProfile.findMany({
      where: status ? { verificationStatus: status } : {},
      orderBy: { createdAt: 'asc' },
      skip: (page - 1) * limit,
      take: limit,
      select: ADMIN_WORKER_VERIFICATION_SELECT,
    }),
    prisma.workerProfile.groupBy({
      by: ['verificationStatus'],
      _count: { verificationStatus: true },
    }),
  ]);

  const countsByStatus = Object.fromEntries(counts.map((c) => [c.verificationStatus, c._count.verificationStatus]));

  res.status(200).json({ workers, page, limit, counts: countsByStatus });
}

export async function approveWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const updated = await prisma.workerProfile.update({
    where: { userId },
    data: { verificationStatus: 'APPROVED' },
  });

  res.status(200).json(updated);
}

export async function rejectWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const updated = await prisma.workerProfile.update({
    where: { userId },
    data: { verificationStatus: 'REJECTED' },
  });

  res.status(200).json(updated);
}

export async function suspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }
  if (user.role === 'ADMIN') {
    res.status(400).json({ error: 'Cannot suspend an admin account' });
    return;
  }

  const updated = await prisma.user.update({
    where: { id: userId },
    data: { suspended: true },
    select: { id: true, email: true, fullName: true, role: true, suspended: true },
  });

  res.status(200).json(updated);
}

export async function unsuspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  const updated = await prisma.user.update({
    where: { id: userId },
    data: { suspended: false },
    select: { id: true, email: true, fullName: true, role: true, suspended: true },
  });

  res.status(200).json(updated);
}

export async function listWorkers(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status =
    statusParam === 'INACTIVE' ||
    statusParam === 'TRIALING' ||
    statusParam === 'ACTIVE' ||
    statusParam === 'PAST_DUE' ||
    statusParam === 'CANCELLED'
      ? statusParam
      : undefined;

  const suspendedParam = req.query.suspended;
  const suspended = suspendedParam === 'true' ? true : suspendedParam === 'false' ? false : undefined;

  const search = typeof req.query.search === 'string' ? req.query.search : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where: Prisma.UserWhereInput = {
    role: 'WORKER' as const,
    ...(suspended !== undefined ? { suspended } : {}),
    ...(status ? { workerProfile: { is: { subscriptionStatus: status } } } : {}),
    ...(search
      ? {
          OR: [
            { fullName: { contains: search, mode: 'insensitive' as const } },
            { email: { contains: search, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const workers = await prisma.user.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      email: true,
      fullName: true,
      createdAt: true,
      suspended: true,
      workerProfile: { select: { trade: true, subscriptionStatus: true, currentPeriodEnd: true } },
      _count: { select: { bookingsAsWorker: true } },
    },
  });

  const workersWithJobCount = workers.map(({ _count, ...worker }) => ({
    ...worker,
    jobCount: _count.bookingsAsWorker,
  }));

  res.status(200).json({ workers: workersWithJobCount, page, limit });
}

export async function listClients(req: AuthenticatedRequest, res: Response): Promise<void> {
  const suspendedParam = req.query.suspended;
  const suspended = suspendedParam === 'true' ? true : suspendedParam === 'false' ? false : undefined;

  const search = typeof req.query.search === 'string' ? req.query.search : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where = {
    role: 'CLIENT' as const,
    ...(suspended !== undefined ? { suspended } : {}),
    ...(search
      ? {
          OR: [
            { fullName: { contains: search, mode: 'insensitive' as const } },
            { email: { contains: search, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const clients = await prisma.user.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      email: true,
      fullName: true,
      createdAt: true,
      suspended: true,
      _count: { select: { bookingsAsClient: true } },
    },
  });

  const clientsWithBookingCount = clients.map(({ _count, ...client }) => ({
    ...client,
    bookingCount: _count.bookingsAsClient,
  }));

  res.status(200).json({ clients: clientsWithBookingCount, page, limit });
}

const createCategorySchema = z.object({
  name: z.string().min(2),
  group: z.string().min(2),
  icon: z.string().min(1),
  sortOrder: z.number().int().optional(),
});

export async function createCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const parseResult = createCategorySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  let category;
  try {
    category = await prisma.category.create({ data: parseResult.data });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'A category with this name already exists' });
      return;
    }
    throw error;
  }

  res.status(201).json(category);
}

const updateCategorySchema = z.object({
  name: z.string().min(2).optional(),
  group: z.string().min(2).optional(),
  icon: z.string().min(1).optional(),
  sortOrder: z.number().int().optional(),
});

export async function updateCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const parseResult = updateCategorySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  let category;
  try {
    category = await prisma.category.update({ where: { id }, data: parseResult.data });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'A category with this name already exists' });
      return;
    }
    throw error;
  }

  res.status(200).json(category);
}

export async function hideCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  const category = await prisma.category.update({ where: { id }, data: { active: false } });

  res.status(200).json(category);
}

export async function showCategory(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const existing = await prisma.category.findUnique({ where: { id } });
  if (!existing) {
    res.status(404).json({ error: 'Category not found' });
    return;
  }

  const category = await prisma.category.update({ where: { id }, data: { active: true } });

  res.status(200).json(category);
}

export async function listCategoriesWithStats(req: AuthenticatedRequest, res: Response): Promise<void> {
  const categories = await prisma.category.findMany({
    orderBy: [{ group: 'asc' }, { sortOrder: 'asc' }],
    include: { _count: { select: { workerProfiles: true } } },
  });

  const jobCounts = await Promise.all(
    categories.map((category) =>
      prisma.booking.count({
        where: { worker: { workerProfile: { is: { categoryId: category.id } } } },
      }),
    ),
  );

  const categoriesWithStats = categories.map((category, index) => {
    const { _count, ...rest } = category;
    return { ...rest, workerCount: _count.workerProfiles, jobCount: jobCounts[index] };
  });

  res.status(200).json({ categories: categoriesWithStats });
}

const ARPU = 5;

export async function getRevenueSummary(req: AuthenticatedRequest, res: Response): Promise<void> {
  const [activeSubscribers, trialingSubscribers, pastDueSubscribers, cancelledSubscribers, totalWorkers, trialsExpiringThisWeek] =
    await Promise.all([
      prisma.workerProfile.count({ where: { subscriptionStatus: 'ACTIVE' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'TRIALING' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'PAST_DUE' } }),
      prisma.workerProfile.count({ where: { subscriptionStatus: 'CANCELLED' } }),
      prisma.workerProfile.count(),
      prisma.workerProfile.count({
        where: {
          subscriptionStatus: 'TRIALING',
          currentPeriodEnd: { lte: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000) },
        },
      }),
    ]);

  res.status(200).json({
    mrr: activeSubscribers * ARPU,
    activeSubscribers,
    trialingSubscribers,
    pastDueSubscribers,
    cancelledSubscribers,
    totalWorkers,
    arpu: ARPU,
    trialsExpiringThisWeek,
  });
}

export async function getMonthlyRevenue(req: AuthenticatedRequest, res: Response): Promise<void> {
  const invoices = await prisma.invoice.findMany({
    where: { status: 'PAID' },
    select: { amount: true, createdAt: true },
    orderBy: { createdAt: 'asc' },
  });

  const revenueByMonth = new Map<string, number>();
  for (const invoice of invoices) {
    const month = invoice.createdAt.toISOString().slice(0, 7);
    revenueByMonth.set(month, (revenueByMonth.get(month) ?? 0) + Number(invoice.amount));
  }

  const months = Array.from(revenueByMonth.entries())
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([month, revenue]) => ({ month, revenue }));

  res.status(200).json({ months });
}

export async function listTransactions(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status = statusParam === 'PAID' || statusParam === 'FAILED' ? statusParam : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const transactions = await prisma.invoice.findMany({
    where: status ? { status } : {},
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      amount: true,
      status: true,
      createdAt: true,
      workerProfile: { select: { trade: true, user: { select: { fullName: true } } } },
    },
  });

  res.status(200).json({ transactions, page, limit });
}
