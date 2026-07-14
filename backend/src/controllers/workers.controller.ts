import { Request, Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { Prisma, SubscriptionStatus } from '@prisma/client';
import { AuthenticatedRequest } from '../middleware/auth';

// Fields safe to expose on PUBLIC worker endpoints. Deliberately EXCLUDES
// govIdUrl and insuranceDocUrl, which are sensitive verification documents
// that must never be returned to unauthenticated callers.
const PUBLIC_WORKER_SELECT = {
  id: true,
  userId: true,
  categoryId: true,
  trade: true,
  bio: true,
  serviceArea: true,
  visitFee: true,
  verificationStatus: true,
  createdAt: true,
  updatedAt: true,
  user: { select: { fullName: true, avatarUrl: true } },
} as const;

// Statuses that make a worker publicly discoverable. INACTIVE (the default a
// profile is created with, before any Stripe checkout), PAST_DUE, and
// CANCELLED are all deliberately excluded -- a worker must be in a live
// trial or a paying subscription to be found by clients.
export const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];

const createWorkerProfileSchema = z.object({
  categoryId: z.string().uuid(),
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive(),
});

export async function createWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = createWorkerProfileSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const category = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an existing category' });
    return;
  }

  const existing = await prisma.workerProfile.findUnique({ where: { userId } });
  if (existing) {
    res.status(409).json({ error: 'Worker profile already exists for this user' });
    return;
  }

  let profile;
  try {
    profile = await prisma.workerProfile.create({
      data: { userId, ...parseResult.data },
    });

    await prisma.user.update({ where: { id: userId }, data: { role: 'WORKER' } });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'Worker profile already exists for this user' });
      return;
    }
    throw error;
  }

  res.status(201).json(profile);
}

export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({
    where: { userId },
    select: {
      ...PUBLIC_WORKER_SELECT,
      subscriptionStatus: true,
      user: { select: { fullName: true, avatarUrl: true, suspended: true } },
    },
  });
  if (
    !profile ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(profile.subscriptionStatus) ||
    profile.user.suspended
  ) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const { subscriptionStatus, user, ...publicProfile } = profile;
  const { suspended, ...publicUser } = user;

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: userId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...publicProfile,
    user: publicUser,
    avgRating: ratingAgg._avg.rating,
    reviewCount: ratingAgg._count.rating,
  });
}

export async function searchWorkers(req: Request, res: Response): Promise<void> {
  const categoryId = typeof req.query.categoryId === 'string' ? req.query.categoryId : undefined;
  const q = typeof req.query.q === 'string' ? req.query.q : undefined;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const where = {
    subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
    user: { suspended: false },
    ...(categoryId ? { categoryId } : {}),
    ...(q
      ? {
          OR: [
            { trade: { contains: q, mode: 'insensitive' as const } },
            { bio: { contains: q, mode: 'insensitive' as const } },
          ],
        }
      : {}),
  };

  const workers = await prisma.workerProfile.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: PUBLIC_WORKER_SELECT,
  });

  const workerUserIds = workers.map((w) => w.userId);
  const ratingGroups =
    workerUserIds.length > 0
      ? await prisma.review.groupBy({
          by: ['targetId'],
          where: { targetId: { in: workerUserIds }, targetWasWorker: true },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];

  const ratingByUserId = new Map(ratingGroups.map((g) => [g.targetId, g]));

  const workersWithRatings = workers.map((worker) => {
    const rating = ratingByUserId.get(worker.userId);
    return {
      ...worker,
      avgRating: rating?._avg.rating ?? null,
      reviewCount: rating?._count.rating ?? 0,
    };
  });

  res.status(200).json({ workers: workersWithRatings, page, limit });
}
