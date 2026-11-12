import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';

const createJobPostSchema = z
  .object({
    categoryId: z.string().uuid(),
    title: z.string().min(3),
    description: z.string().min(3),
    photoUrls: z.array(z.string().url()).optional(),
    address: z.string().min(3),
    areaLabel: z.string().min(2),
    urgency: z.enum(['ASAP', 'THIS_WEEK', 'FLEXIBLE']),
    budgetMode: z.enum(['OPEN_TO_QUOTES', 'SET_RANGE']),
    budgetMin: z.number().positive().optional(),
    budgetMax: z.number().positive().optional(),
  })
  .refine(
    (data) =>
      data.budgetMode !== 'SET_RANGE' ||
      (data.budgetMin !== undefined && data.budgetMax !== undefined && data.budgetMin <= data.budgetMax),
    {
      message: 'budgetMin and budgetMax are required and budgetMin must be <= budgetMax when budgetMode is SET_RANGE',
      path: ['budgetMin'],
    }
  );

export async function createJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  if (req.user?.role === 'ADMIN') {
    res.status(400).json({ error: 'Admin accounts cannot post jobs' });
    return;
  }

  const parseResult = createJobPostSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { categoryId, budgetMode, budgetMin, budgetMax, photoUrls, ...rest } = parseResult.data;

  const category = await prisma.category.findUnique({ where: { id: categoryId } });
  if (!category || !category.active) {
    res.status(400).json({ error: 'categoryId does not match an existing category' });
    return;
  }

  const jobPost = await prisma.jobPost.create({
    data: {
      clientId,
      categoryId,
      budgetMode,
      budgetMin: budgetMode === 'SET_RANGE' ? budgetMin : null,
      budgetMax: budgetMode === 'SET_RANGE' ? budgetMax : null,
      photoUrls: photoUrls ?? [],
      ...rest,
      // The area is shown to every pro on the Job Board; the address is not. Old app builds sent the
      // street as the area, so an area that starts with a street number (or is the address) is replaced.
      areaLabel: /^\d/.test(rest.areaLabel.trim()) || rest.areaLabel.trim() === rest.address.trim() ? 'Local area' : rest.areaLabel,
    },
  });

  res.status(201).json(jobPost);
}

export async function listMyJobPosts(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const jobPosts = await prisma.jobPost.findMany({
    where: { clientId },
    orderBy: { createdAt: 'desc' },
    include: {
      category: true,
      offers: {
        orderBy: { createdAt: 'asc' },
        include: {
          worker: {
            select: {
              id: true,
              fullName: true,
              avatarUrl: true,
              trade: true,
            },
          },
        },
      },
    },
  });

  const completedBookings = await prisma.booking.findMany({
    where: { clientId, status: 'COMPLETED', jobPostId: { not: null } },
    select: { jobPostId: true },
  });

  const completedJobPostIds = new Set(completedBookings.map((b) => b.jobPostId));

  const result = jobPosts.map((jp) => {
    let status = jp.status;
    if ((status === 'FILLED' || status === 'IN_PROGRESS') && completedJobPostIds.has(jp.id)) {
      status = 'COMPLETED' as any;
    }
    return { ...jp, status };
  });

  res.status(200).json({ jobPosts: result });
}

export async function listJobBoard(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const worker = await prisma.worker.findUnique({
    where: { id: workerId },
  });

  if (
    !worker ||
    worker.verificationStatus !== 'APPROVED' ||
    !VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus) ||
    worker.suspended
  ) {
    res.status(403).json({ error: 'Only verified, active workers can browse the Job Board' });
    return;
  }

  let jobPosts = await prisma.jobPost.findMany({
    where: { status: 'ACTIVE', categoryId: worker.categoryId },
    orderBy: { createdAt: 'desc' },
    include: {
      category: true,
      offers: { where: { workerId }, select: { id: true } },
      _count: { select: { offers: true } },
    },
  });

  if (jobPosts.length === 0) {
    jobPosts = await prisma.jobPost.findMany({
      where: { status: 'ACTIVE' },
      orderBy: { createdAt: 'desc' },
      include: {
        category: true,
        offers: { where: { workerId }, select: { id: true } },
      _count: { select: { offers: true } },
      },
    });
  }

  const result = jobPosts.map((jp) => {
    const { address, offers, _count, ...publicFields } = jp;
    // Competing offers stay hidden from workers; only their number is shown.
    return { ...publicFields, offers: _count.offers, hasOffered: offers.length > 0 };
  });

  res.status(200).json({ jobPosts: result });
}

export async function getJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const jobPost = await prisma.jobPost.findUnique({
    where: { id },
    include: {
      offers: {
        orderBy: { createdAt: 'asc' },
        include: { worker: { select: { id: true, fullName: true, avatarUrl: true, trade: true } } },
      },
    },
  });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.clientId === userId) {
    res.status(200).json(jobPost);
    return;
  }

  const worker = await prisma.worker.findUnique({
    where: { id: userId },
  });

  const isGatedWorker =
    !!worker &&
    worker.verificationStatus === 'APPROVED' &&
    VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus) &&
    !worker.suspended;

  if (!isGatedWorker) {
    res.status(403).json({ error: 'You do not have access to this job post' });
    return;
  }

  // Workers never see the address (revealed only after their offer is
  // accepted) or the list of competing offers -- only whether they
  // personally have already offered.
  const { address, offers, ...publicJobPost } = jobPost;
  res.status(200).json({ ...publicJobPost, hasOffered: offers.some((o) => o.workerId === userId) });
}

export async function cancelJobPost(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const jobPost = await prisma.jobPost.findUnique({ where: { id } });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can cancel it' });
    return;
  }

  if (jobPost.status !== 'ACTIVE') {
    res.status(409).json({ error: `Cannot cancel a job post with status ${jobPost.status}` });
    return;
  }

  const updated = await prisma.jobPost.update({ where: { id }, data: { status: 'CANCELLED' } });

  res.status(200).json(updated);
}
