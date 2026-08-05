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
  const authorId = req.user?.userId;
  if (!authorId) {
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

  const isClientAuthor = booking.clientId === authorId;
  const isWorkerAuthor = booking.workerId === authorId;

  if (!isClientAuthor && !isWorkerAuthor) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  if (booking.status !== 'COMPLETED') {
    res.status(409).json({ error: 'You can only review a completed booking' });
    return;
  }

  const targetWasWorker = isClientAuthor;
  const authorClientId = isClientAuthor ? authorId : null;
  const authorWorkerId = isWorkerAuthor ? authorId : null;
  const targetWorkerId = isClientAuthor ? booking.workerId : null;
  const targetClientId = isWorkerAuthor ? booking.clientId : null;

  const { rating, tags, comment } = parseResult.data;

  try {
    const review = await prisma.review.create({
      data: {
        bookingId,
        authorClientId,
        authorWorkerId,
        targetWorkerId,
        targetClientId,
        targetWasWorker,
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

export async function listWorkerReviews(req: Request, res: Response): Promise<void> {
  const { workerId } = req.params;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const reviews = await prisma.review.findMany({
    where: { targetWorkerId: workerId, targetWasWorker: true },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      rating: true,
      tags: true,
      comment: true,
      createdAt: true,
      authorClient: { select: { fullName: true } },
    },
  });

  res.status(200).json({ reviews, page, limit });
}

export async function listClientReviews(req: Request, res: Response): Promise<void> {
  const { clientId } = req.params;
  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(50, Math.max(1, Math.floor(Number(req.query.limit) || 20)));

  const reviews = await prisma.review.findMany({
    where: { targetClientId: clientId, targetWasWorker: false },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    select: {
      id: true,
      rating: true,
      tags: true,
      comment: true,
      createdAt: true,
      authorWorker: { select: { fullName: true } },
    },
  });

  res.status(200).json({ reviews, page, limit });
}
