import { Request, Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { SubscriptionStatus } from '@prisma/client';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';

export const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];

const createWorkerProfileSchema = z.object({
  categoryId: z.string().uuid().optional(),
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive().optional().default(50),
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

  let { categoryId, trade, bio, serviceArea, visitFee } = parseResult.data;

  if (!categoryId) {
    const matchedCategory = await prisma.category.findFirst({
      where: {
        active: true,
        OR: [
          { name: { contains: trade, mode: 'insensitive' } },
          { group: { contains: trade, mode: 'insensitive' } },
        ],
      },
    });
    const fallbackCategory = matchedCategory ?? (await prisma.category.findFirst({ where: { active: true } }));
    if (!fallbackCategory) {
      res.status(400).json({ error: 'No active category found in database' });
      return;
    }
    categoryId = fallbackCategory.id;
  } else {
    const category = await prisma.category.findUnique({ where: { id: categoryId } });
    if (!category || !category.active) {
      res.status(400).json({ error: 'categoryId does not match an existing category' });
      return;
    }
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (!worker) {
    res.status(404).json({ error: 'Worker user account not found' });
    return;
  }

  const updatedWorker = await prisma.worker.update({
    where: { id: userId },
    data: {
      categoryId,
      trade,
      bio,
      serviceArea,
      visitFee,
    },
  });

  res.status(201).json({
    id: updatedWorker.id,
    userId: updatedWorker.id,
    categoryId: updatedWorker.categoryId,
    trade: updatedWorker.trade,
    bio: updatedWorker.bio,
    serviceArea: updatedWorker.serviceArea,
    visitFee: updatedWorker.visitFee,
    verificationStatus: updatedWorker.verificationStatus,
    createdAt: updatedWorker.createdAt,
    updatedAt: updatedWorker.updatedAt,
    user: { fullName: updatedWorker.fullName, avatarUrl: updatedWorker.avatarUrl },
  });
}

export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const worker = await prisma.worker.findUnique({
    where: { id: userId },
  });

  if (
    !worker ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus) ||
    worker.suspended
  ) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const ratingAgg = await prisma.review.aggregate({
    where: { targetWorkerId: userId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    id: worker.id,
    userId: worker.id,
    categoryId: worker.categoryId,
    trade: worker.trade,
    bio: worker.bio,
    serviceArea: worker.serviceArea,
    visitFee: worker.visitFee,
    verificationStatus: worker.verificationStatus,
    createdAt: worker.createdAt,
    updatedAt: worker.updatedAt,
    user: { fullName: worker.fullName, avatarUrl: worker.avatarUrl },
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
    suspended: false,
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

  const workers = await prisma.worker.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
  });

  const workerIds = workers.map((w) => w.id);
  const ratingGroups =
    workerIds.length > 0
      ? await prisma.review.groupBy({
          by: ['targetWorkerId'],
          where: { targetWorkerId: { in: workerIds }, targetWasWorker: true },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];

  const ratingByUserId = new Map(ratingGroups.map((g) => [g.targetWorkerId, g]));

  const workersWithRatings = workers.map((worker) => {
    const rating = ratingByUserId.get(worker.id);
    return {
      id: worker.id,
      userId: worker.id,
      categoryId: worker.categoryId,
      trade: worker.trade,
      bio: worker.bio,
      serviceArea: worker.serviceArea,
      visitFee: worker.visitFee,
      verificationStatus: worker.verificationStatus,
      createdAt: worker.createdAt,
      updatedAt: worker.updatedAt,
      user: { fullName: worker.fullName, avatarUrl: worker.avatarUrl },
      avgRating: rating?._avg.rating ?? null,
      reviewCount: rating?._count.rating ?? 0,
    };
  });

  res.status(200).json({ workers: workersWithRatings, page, limit });
}

export async function uploadGovId(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as Request & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const url = await uploadBuffer(file.buffer, 'verification_ids');

  const worker = await prisma.worker.update({
    where: { id: userId },
    data: { govIdUrl: url, verificationStatus: 'PENDING' },
  });

  res.status(200).json({ govIdUrl: worker.govIdUrl, verificationStatus: worker.verificationStatus });
}

export async function uploadInsurance(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as Request & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const url = await uploadBuffer(file.buffer, 'verification_insurance');

  const worker = await prisma.worker.update({
    where: { id: userId },
    data: { insuranceDocUrl: url, verificationStatus: 'PENDING' },
  });

  res.status(200).json({ insuranceDocUrl: worker.insuranceDocUrl, verificationStatus: worker.verificationStatus });
}
