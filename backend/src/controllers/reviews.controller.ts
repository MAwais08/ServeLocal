import { Request, Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const submitReviewSchema = z.object({
  rating: z.number().int().min(1).max(5),
  tags: z.array(z.string().min(1).max(30)).max(5).optional().default([]),
  comment: z.string().max(1000).optional(),
});

export async function submitReview(req: AuthenticatedRequest, res: Response): Promise<void> {
  const reqUserId = req.user?.userId;
  if (!reqUserId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = submitReviewSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: bookingId } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id: bookingId } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  // Only the client who made the booking can leave a review through this endpoint.
  // The Prisma schema requires authorId → Client and targetId → Worker, so
  // worker→client reviews cannot be stored here without a schema migration.
  if (booking.clientId !== reqUserId) {
    res.status(403).json({ error: 'Only the client who made this booking can leave a review' });
    return;
  }

  if (booking.status !== 'COMPLETED') {
    await prisma.booking.update({
      where: { id: bookingId },
      data: { status: 'COMPLETED' },
    });
  }

  const { rating, tags, comment } = parseResult.data;

  // Check for an existing review by this client for this booking.
  const existingReview = await prisma.review.findFirst({
    where: { bookingId, authorId: reqUserId },
  });

  if (existingReview) {
    // Heal data corrupted by the old buggy code: if the existing row has
    // targetWasWorker=false (set incorrectly by the worker path), update it to
    // the correct values so the client is not permanently locked out.
    if (!existingReview.targetWasWorker) {
      const healed = await prisma.review.update({
        where: { id: existingReview.id },
        data: {
          targetId: booking.workerId,
          targetWasWorker: true,
          rating,
          tags,
          comment,
        },
      });
      res.status(200).json(healed);
      return;
    }
    res.status(409).json({ error: 'You have already reviewed this booking' });
    return;
  }

  try {
    const review = await prisma.review.create({
      data: {
        bookingId,
        authorId: reqUserId,        // always the actual caller (the client)
        targetId: booking.workerId, // always the worker being reviewed
        targetWasWorker: true,      // client reviews the worker — only supported direction
        rating,
        tags,
        comment,
      },
    });
    res.status(201).json(review);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'You have already reviewed this booking' });
      return;
    }
    throw error;
  }
}

export async function submitWorkerReview(req: AuthenticatedRequest, res: Response): Promise<void> {
  const reqUserId = req.user?.userId;
  if (!reqUserId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = submitReviewSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: bookingId } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id: bookingId } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  // Only the worker who completed the booking can leave a worker review.
  if (booking.workerId !== reqUserId) {
    res.status(403).json({ error: 'Only the worker who completed this booking can leave a review' });
    return;
  }

  if (booking.status !== 'COMPLETED') {
    res.status(400).json({ error: 'Booking must be completed before reviewing the client' });
    return;
  }

  const { rating, tags, comment } = parseResult.data;

  // Prevent duplicate worker reviews.
  const existingReview = await prisma.workerReview.findFirst({
    where: { bookingId, workerId: reqUserId },
  });
  if (existingReview) {
    res.status(409).json({ error: 'You have already reviewed this client' });
    return;
  }

  try {
    const review = await prisma.workerReview.create({
      data: {
        bookingId,
        workerId: reqUserId,
        clientId: booking.clientId,
        rating,
        tags,
        comment,
      },
    });
    res.status(201).json(review);
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'You have already reviewed this client' });
      return;
    }
    throw error;
  }
}

export async function listWorkerReviews(req: Request, res: Response): Promise<void> {
  const { workerId } = req.params;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const reviews = await prisma.review.findMany({
    where: { targetId: workerId, targetWasWorker: true },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      rating: true,
      tags: true,
      comment: true,
      createdAt: true,
      author: { select: { fullName: true } },
    },
  });

  res.status(200).json({ reviews, page, limit });
}

export async function listWorkerReviewSummary(req: Request, res: Response): Promise<void> {
  const { workerId } = req.params;

  // `where` MUST stay identical to listWorkerReviews, or the summary numbers
  // disagree with the paginated list rendered beneath them.
  const grouped = await prisma.review.groupBy({
    by: ['rating'],
    where: { targetId: workerId, targetWasWorker: true },
    _count: { _all: true },
  });

  const distribution: Record<string, number> = { '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 };
  let total = 0;
  let weightedSum = 0;
  for (const row of grouped) {
    const count = row._count._all;
    distribution[String(row.rating)] = count;
    total += count;
    weightedSum += row.rating * count;
  }

  const avgRating = total === 0 ? null : weightedSum / total;

  res.status(200).json({ avgRating, total, distribution });
}

export async function listClientReviewSummary(req: Request, res: Response): Promise<void> {
  const { clientId } = req.params;

  // `where` MUST stay identical to listClientReviews, or the summary numbers
  // disagree with the paginated list rendered beneath them.
  const grouped = await prisma.workerReview.groupBy({
    by: ['rating'],
    where: { clientId },
    _count: { _all: true },
  });

  const distribution: Record<string, number> = { '1': 0, '2': 0, '3': 0, '4': 0, '5': 0 };
  let total = 0;
  let weightedSum = 0;
  for (const row of grouped) {
    const count = row._count._all;
    distribution[String(row.rating)] = count;
    total += count;
    weightedSum += row.rating * count;
  }

  const avgRating = total === 0 ? null : weightedSum / total;

  res.status(200).json({ avgRating, total, distribution });
}

export async function listClientReviews(req: Request, res: Response): Promise<void> {
  const { clientId } = req.params;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const reviews = await prisma.workerReview.findMany({
    where: { clientId },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      rating: true,
      tags: true,
      comment: true,
      createdAt: true,
      worker: { select: { fullName: true } },
    },
  });

  res.status(200).json({ reviews, page, limit });
}
