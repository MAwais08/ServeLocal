import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

const createGigSchema = z.object({
  categoryId: z.string().uuid(),
  title: z.string().min(3).max(100),
  description: z.string().min(10),
  price: z.number().positive(),
  priceType: z.enum(['FIXED', 'HOURLY', 'STARTING_AT']).default('FIXED'),
  estimatedDurationMinutes: z.number().int().positive().optional(),
  turnaround: z.string().optional(),
  whatsIncluded: z.array(z.string()).optional(),
  photoUrls: z.array(z.string().url()).optional(),
});

const updateGigSchema = z.object({
  categoryId: z.string().uuid().optional(),
  title: z.string().min(3).max(100).optional(),
  description: z.string().min(10).optional(),
  price: z.number().positive().optional(),
  priceType: z.enum(['FIXED', 'HOURLY', 'STARTING_AT']).optional(),
  estimatedDurationMinutes: z.number().int().positive().nullable().optional(),
  turnaround: z.string().nullable().optional(),
  whatsIncluded: z.array(z.string()).optional(),
  photoUrls: z.array(z.string().url()).optional(),
  active: z.boolean().optional(),
});

export async function createGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (
    !worker ||
    worker.verificationStatus !== 'APPROVED' ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus) ||
    worker.suspended
  ) {
    res.status(403).json({ error: 'Only verified, active, non-suspended workers can create gigs' });
    return;
  }

  const parseResult = createGigSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { categoryId, photoUrls, ...rest } = parseResult.data;

  const category = await prisma.category.findUnique({ where: { id: categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an active category' });
    return;
  }

  const gig = await prisma.gig.create({
    data: {
      workerId: userId,
      categoryId,
      photoUrls: photoUrls ?? [],
      ...rest,
    },
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(201).json(gig);
}

export async function getMyGigs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const gigs = await prisma.gig.findMany({
    where: { workerId: userId },
    orderBy: { createdAt: 'desc' },
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(200).json(gigs);
}

export async function listGigs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { categoryId, query, page = '1', limit = '20' } = req.query;

  const pageNum = Math.max(1, parseInt(page as string, 10) || 1);
  const limitNum = Math.min(50, Math.max(1, parseInt(limit as string, 10) || 20));
  const skip = (pageNum - 1) * limitNum;

  const whereClause: any = {
    active: true,
    category: { active: true },
    worker: {
      verificationStatus: 'APPROVED',
      subscriptionStatus: { in: VISIBLE_SUBSCRIPTION_STATUSES },
      suspended: false,
      vacationMode: false,
    },
  };

  if (categoryId && typeof categoryId === 'string') {
    whereClause.categoryId = categoryId;
  }

  if (query && typeof query === 'string' && query.trim().length > 0) {
    const q = query.trim();
    whereClause.OR = [
      { title: { contains: q, mode: 'insensitive' } },
      { description: { contains: q, mode: 'insensitive' } },
    ];
  }

  const [gigs, total] = await Promise.all([
    prisma.gig.findMany({
      where: whereClause,
      orderBy: { createdAt: 'desc' },
      skip,
      take: limitNum,
      include: {
        category: { select: { id: true, name: true, group: true, icon: true } },
        worker: {
          select: {
            id: true,
            fullName: true,
            avatarUrl: true,
            trade: true,
            visitFee: true,
            location: true,
          },
        },
      },
    }),
    prisma.gig.count({ where: whereClause }),
  ]);

  const gigWorkerIds = [...new Set(gigs.map((g) => g.workerId))];
  const ratingGroups =
    gigWorkerIds.length > 0
      ? await prisma.review.groupBy({
          by: ['targetId'],
          where: { targetId: { in: gigWorkerIds }, targetWasWorker: true },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];
  const ratingByWorkerId = new Map(ratingGroups.map((g) => [g.targetId, g]));

  const gigsWithRatings = gigs.map((gig) => {
    const rating = ratingByWorkerId.get(gig.workerId);
    return {
      ...gig,
      worker: {
        ...gig.worker,
        avgRating: rating?._avg.rating ?? null,
        reviewCount: rating?._count.rating ?? 0,
      },
    };
  });

  res.status(200).json({ gigs: gigsWithRatings, total, page: pageNum, limit: limitNum });
}

export async function getGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { id } = req.params;

  const gig = await prisma.gig.findUnique({
    where: { id },
    include: {
      category: { select: { id: true, name: true, group: true, icon: true } },
      worker: {
        select: {
          id: true,
          fullName: true,
          avatarUrl: true,
          trade: true,
          visitFee: true,
          location: true,
        },
      },
    },
  });

  if (!gig) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  // Increment views count atomically
  await prisma.gig.update({
    where: { id },
    data: { viewsCount: { increment: 1 } },
  });

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: gig.workerId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  res.status(200).json({
    ...gig,
    worker: {
      ...gig.worker,
      avgRating: ratingAgg._avg.rating,
      reviewCount: ratingAgg._count.rating,
    },
  });
}

export async function updateGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const existing = await prisma.gig.findUnique({ where: { id } });

  if (!existing) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  if (existing.workerId !== userId) {
    res.status(403).json({ error: 'Only the creator of this gig can update it' });
    return;
  }

  const parseResult = updateGigSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  if (parseResult.data.categoryId) {
    const cat = await prisma.category.findUnique({ where: { id: parseResult.data.categoryId } });
    if (!cat || !cat.active) {
      res.status(400).json({ error: 'categoryId does not match an active category' });
      return;
    }
  }

  const updated = await prisma.gig.update({
    where: { id },
    data: parseResult.data,
    include: {
      category: { select: { id: true, name: true, group: true } },
    },
  });

  res.status(200).json(updated);
}

export async function deleteGig(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const existing = await prisma.gig.findUnique({ where: { id } });

  if (!existing) {
    res.status(404).json({ error: 'Gig not found' });
    return;
  }

  if (existing.workerId !== userId) {
    res.status(403).json({ error: 'Only the creator of this gig can delete it' });
    return;
  }

  await prisma.gig.delete({ where: { id } });
  res.status(200).json({ message: 'Gig deleted successfully' });
}

export async function uploadGigPhoto(req: AuthenticatedRequest, res: Response): Promise<void> {
  if (!req.file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const photoUrl = await uploadBuffer(req.file.buffer, 'gigs');
  res.status(200).json({ photoUrl });
}
