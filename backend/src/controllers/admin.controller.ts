import { Response } from 'express';
import { z } from 'zod';
import { Prisma, SubscriptionStatus, VerificationStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { forgetAccountStatus } from '../middleware/auth';
import { AdminRequest as AuthenticatedRequest } from '../middleware/adminAuth';
import { audit } from '../services/audit.service';
import { notify } from '../services/notifications.service';
import { sendVerificationDecisionEmail } from '../services/email.service';
import { signedDocumentUrl } from '../services/cloudinary.service';

export async function listWorkerVerifications(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status: VerificationStatus | undefined =
    statusParam === 'UNSUBMITTED' ||
    statusParam === 'PENDING' ||
    statusParam === 'APPROVED' ||
    statusParam === 'REJECTED'
      ? statusParam
      : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const [workers, counts] = await Promise.all([
    prisma.worker.findMany({
      where: status ? { verificationStatus: status } : {},
      orderBy: { createdAt: 'asc' },
      skip: (page - 1) * limit,
      take: limit,
      select: {
        id: true,
        trade: true,
        verificationStatus: true,
        govIdUrl: true,
        insuranceDocUrl: true,
        createdAt: true,
        fullName: true,
        email: true,
        category: { select: { name: true } },
      },
    }),
    prisma.worker.groupBy({
      by: ['verificationStatus'],
      _count: { verificationStatus: true },
    }),
  ]);

  const countsByStatus = Object.fromEntries(counts.map((c) => [c.verificationStatus, c._count.verificationStatus]));

  const formattedWorkers = workers.map((w) => ({
    id: w.id,
    userId: w.id,
    trade: w.trade,
    verificationStatus: w.verificationStatus,
    govIdUrl: signedDocumentUrl(w.govIdUrl),
    insuranceDocUrl: signedDocumentUrl(w.insuranceDocUrl),
    createdAt: w.createdAt,
    user: { fullName: w.fullName, email: w.email },
    category: w.category,
  }));

  res.status(200).json({ workers: formattedWorkers, page, limit, counts: countsByStatus });
}

export async function approveWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.worker.findUnique({ where: { id: userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  // Approving twice must not notify twice.
  if (profile.verificationStatus === 'APPROVED') {
    res.status(200).json(profile);
    return;
  }

  const updated = await prisma.worker.update({
    where: { id: userId },
    data: { verificationStatus: 'APPROVED' },
  });
  await audit(req.admin?.id, 'worker.approved', 'worker', userId);
  void notify(userId, { type: 'verification_approved', title: "You're verified", body: 'Your profile is approved. You can now take jobs.' });
  void sendVerificationDecisionEmail(profile.email, profile.fullName, true);

  res.status(200).json(updated);
}

export async function rejectWorkerVerification(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.worker.findUnique({ where: { id: userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const updated = await prisma.worker.update({
    where: { id: userId },
    data: { verificationStatus: 'REJECTED' },
  });
  const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim().slice(0, 500) : '';
  await audit(req.admin?.id, 'worker.rejected', 'worker', userId, reason ? { reason } : undefined);
  void notify(userId, {
    type: 'verification_rejected',
    title: 'Verification needs attention',
    body: reason || 'Your documents were not accepted. Please upload clearer copies.',
  });
  void sendVerificationDecisionEmail(profile.email, profile.fullName, false, reason);

  res.status(200).json(updated);
}

export async function suspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) {
    const updated = await prisma.client.update({
      where: { id: userId },
      data: { suspended: true },
    });
    forgetAccountStatus(userId);
    await audit(req.admin?.id, 'user.suspended', 'client', userId, req.body?.reason ? { reason: String(req.body.reason).slice(0, 500) } : undefined);
    res.status(200).json({ id: updated.id, email: updated.email, fullName: updated.fullName, role: 'CLIENT', suspended: updated.suspended });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (worker) {
    const updated = await prisma.worker.update({
      where: { id: userId },
      data: { suspended: true },
    });
    forgetAccountStatus(userId);
    await audit(req.admin?.id, 'user.suspended', 'worker', userId, req.body?.reason ? { reason: String(req.body.reason).slice(0, 500) } : undefined);
    res.status(200).json({ id: updated.id, email: updated.email, fullName: updated.fullName, role: 'WORKER', suspended: updated.suspended });
    return;
  }

  res.status(404).json({ error: 'User not found' });
}

export async function unsuspendUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) {
    const updated = await prisma.client.update({
      where: { id: userId },
      data: { suspended: false },
    });
    forgetAccountStatus(userId);
    await audit(req.admin?.id, 'user.unsuspended', 'client', userId, req.body?.reason ? { reason: String(req.body.reason).slice(0, 500) } : undefined);
    res.status(200).json({ id: updated.id, email: updated.email, fullName: updated.fullName, role: 'CLIENT', suspended: updated.suspended });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (worker) {
    const updated = await prisma.worker.update({
      where: { id: userId },
      data: { suspended: false },
    });
    forgetAccountStatus(userId);
    await audit(req.admin?.id, 'user.unsuspended', 'worker', userId, req.body?.reason ? { reason: String(req.body.reason).slice(0, 500) } : undefined);
    res.status(200).json({ id: updated.id, email: updated.email, fullName: updated.fullName, role: 'WORKER', suspended: updated.suspended });
    return;
  }

  res.status(404).json({ error: 'User not found' });
}

export async function listWorkers(req: AuthenticatedRequest, res: Response): Promise<void> {
  const statusParam = req.query.status;
  const status: SubscriptionStatus | undefined =
    statusParam === 'INACTIVE' ||
    statusParam === 'TRIALING' ||
    statusParam === 'ACTIVE' ||
    statusParam === 'PAST_DUE' ||
    statusParam === 'CANCELED'
      ? statusParam
      : undefined;

  const suspendedParam = req.query.suspended;
  const suspended = suspendedParam === 'true' ? true : suspendedParam === 'false' ? false : undefined;

  const search = typeof req.query.search === 'string' ? req.query.search : undefined;

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where: Prisma.WorkerWhereInput = {
    ...(suspended !== undefined ? { suspended } : {}),
    ...(status ? { subscriptionStatus: status } : {}),
    ...(search
      ? {
          OR: [
            { fullName: { contains: search, mode: 'insensitive' as const } },
            { email: { contains: search, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const workers = await prisma.worker.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: {
      _count: { select: { bookingsAsWorker: true } },
    },
  });

  const workersWithJobCount = workers.map(({ _count, ...worker }) => ({
    id: worker.id,
    email: worker.email,
    fullName: worker.fullName,
    createdAt: worker.createdAt,
    suspended: worker.suspended,
    workerProfile: { trade: worker.trade, subscriptionStatus: worker.subscriptionStatus, currentPeriodEnd: worker.currentPeriodEnd },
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

  const clients = await prisma.client.findMany({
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
    include: { _count: { select: { workers: true } } },
  });

  const jobCounts = await Promise.all(
    categories.map((category) =>
      prisma.booking.count({
        where: { worker: { categoryId: category.id } },
      }),
    ),
  );

  const categoriesWithStats = categories.map((category, index) => {
    const { _count, ...rest } = category;
    return { ...rest, workerCount: _count.workers, jobCount: jobCounts[index] };
  });

  res.status(200).json({ categories: categoriesWithStats });
}

const ARPU = 5;

export async function getRevenueSummary(req: AuthenticatedRequest, res: Response): Promise<void> {
  const [activeSubscribers, trialingSubscribers, pastDueSubscribers, cancelledSubscribers, totalWorkers, trialsExpiringThisWeek] =
    await Promise.all([
      prisma.worker.count({ where: { subscriptionStatus: 'ACTIVE' } }),
      prisma.worker.count({ where: { subscriptionStatus: 'TRIALING' } }),
      prisma.worker.count({ where: { subscriptionStatus: 'PAST_DUE' } }),
      prisma.worker.count({ where: { subscriptionStatus: 'CANCELED' } }),
      prisma.worker.count(),
      prisma.worker.count({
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
  const status = statusParam === 'PAID' || statusParam === 'OPEN' || statusParam === 'VOID' || statusParam === 'UNCOLLECTIBLE' ? statusParam : undefined;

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
      worker: { select: { trade: true, fullName: true } },
    },
  });

  const formatted = transactions.map((t) => ({
    id: t.id,
    amount: t.amount,
    status: t.status,
    createdAt: t.createdAt,
    workerProfile: { trade: t.worker.trade, user: { fullName: t.worker.fullName } },
  }));

  res.status(200).json({ transactions: formatted, page, limit });
}
