import { Request, Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { SubscriptionStatus } from '@prisma/client';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadPrivateBuffer } from '../services/cloudinary.service';
import { calculateWorkerAvailability, isValidTimeZone } from '../services/booking-validation.service';

export const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];

const createWorkerProfileSchema = z.object({
  categoryId: z.string().uuid().optional(),
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive().optional().default(50),
  timeZone: z.string().refine(isValidTimeZone, 'Unknown time zone').optional(),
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

  let { categoryId, trade, bio, serviceArea, visitFee, timeZone } = parseResult.data;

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
      ...(timeZone ? { timeZone } : {}),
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
    worker.suspended ||
    worker.vacationMode
  ) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  const ratingAgg = await prisma.review.aggregate({
    where: { targetId: userId, targetWasWorker: true },
    _avg: { rating: true },
    _count: { rating: true },
  });

  const jobsDone = await prisma.booking.count({ where: { workerId: userId, status: 'COMPLETED' } });

  res.status(200).json({
    jobsDone,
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
    vacationMode: false,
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
          by: ['targetId'],
          where: { targetId: { in: workerIds }, targetWasWorker: true },
          _avg: { rating: true },
          _count: { rating: true },
        })
      : [];

  const ratingByUserId = new Map(ratingGroups.map((g) => [g.targetId, g]));
  const doneGroups =
    workerIds.length > 0
      ? await prisma.booking.groupBy({
          by: ['workerId'],
          where: { workerId: { in: workerIds }, status: 'COMPLETED' },
          _count: { _all: true },
        })
      : [];
  const jobsDoneByWorker = new Map(doneGroups.map((g) => [g.workerId, g._count._all]));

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
      jobsDone: jobsDoneByWorker.get(worker.id) ?? 0,
    };
  });

  res.status(200).json({ workers: workersWithRatings, page, limit });
}

function requireWorker(req: AuthenticatedRequest, res: Response): string | null {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return null;
  }
  if (req.user?.role !== 'WORKER') {
    res.status(403).json({ error: 'Only workers have a calendar' });
    return null;
  }
  return userId;
}

const dateOnlySchema = z.object({
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'date must be YYYY-MM-DD'),
});

export async function listBlockedDates(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const rows = await prisma.blockedDate.findMany({ where: { workerId }, orderBy: { date: 'asc' } });
  res.status(200).json({ dates: rows.map((r) => r.date.toISOString().slice(0, 10)) });
}

export async function addBlockedDate(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const parseResult = dateOnlySchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  await prisma.blockedDate.upsert({
    where: { workerId_date: { workerId, date: new Date(parseResult.data.date) } },
    create: { workerId, date: new Date(parseResult.data.date) },
    update: {},
  });

  const rows = await prisma.blockedDate.findMany({ where: { workerId }, orderBy: { date: 'asc' } });
  res.status(201).json({ dates: rows.map((r) => r.date.toISOString().slice(0, 10)) });
}

export async function removeBlockedDate(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const parseResult = dateOnlySchema.safeParse({ date: req.params.date });
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  await prisma.blockedDate.deleteMany({ where: { workerId, date: new Date(parseResult.data.date) } });

  const rows = await prisma.blockedDate.findMany({ where: { workerId }, orderBy: { date: 'asc' } });
  res.status(200).json({ dates: rows.map((r) => r.date.toISOString().slice(0, 10)) });
}

export const DEFAULT_WORKING_HOURS = [
  { weekday: 1, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 2, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 3, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 4, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 5, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 6, isOpen: true, startTime: '10:00', endTime: '16:00' },
  { weekday: 7, isOpen: false, startTime: null, endTime: null },
];

export async function listWorkingHours(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const rows = await prisma.workingHours.findMany({ where: { workerId }, orderBy: { weekday: 'asc' } });
  if (rows.length === 0) {
    res.status(200).json({ hours: DEFAULT_WORKING_HOURS });
    return;
  }

  res.status(200).json({
    hours: rows.map((r) => ({
      weekday: r.weekday,
      isOpen: r.isOpen,
      startTime: r.startTime,
      endTime: r.endTime,
    })),
  });
}

const timeSchema = z
  .string()
  .regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'time must be HH:mm 24h')
  .nullable();

const workingHoursDaySchema = z
  .object({
    weekday: z.number().int().min(1).max(7),
    isOpen: z.boolean(),
    startTime: timeSchema,
    endTime: timeSchema,
  })
  .refine((d) => !d.isOpen || (d.startTime && d.endTime), {
    message: 'startTime and endTime are required when isOpen is true',
  });

const setWorkingHoursSchema = z.object({
  hours: z.array(workingHoursDaySchema).length(7),
});

export async function setWorkingHours(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const parseResult = setWorkingHoursSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const weekdays = parseResult.data.hours.map((h) => h.weekday);
  if (new Set(weekdays).size !== 7) {
    res.status(400).json({ error: 'hours must include each weekday 1-7 exactly once' });
    return;
  }

  await prisma.$transaction(
    parseResult.data.hours.map((h) =>
      prisma.workingHours.upsert({
        where: { workerId_weekday: { workerId, weekday: h.weekday } },
        create: {
          workerId,
          weekday: h.weekday,
          isOpen: h.isOpen,
          startTime: h.isOpen ? h.startTime : null,
          endTime: h.isOpen ? h.endTime : null,
        },
        update: {
          isOpen: h.isOpen,
          startTime: h.isOpen ? h.startTime : null,
          endTime: h.isOpen ? h.endTime : null,
        },
      }),
    ),
  );

  const rows = await prisma.workingHours.findMany({ where: { workerId }, orderBy: { weekday: 'asc' } });
  res.status(200).json({
    hours: rows.map((r) => ({
      weekday: r.weekday,
      isOpen: r.isOpen,
      startTime: r.startTime,
      endTime: r.endTime,
    })),
  });
}

export async function getVacationMode(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const worker = await prisma.worker.findUnique({ where: { id: workerId } });
  res.status(200).json({ vacationMode: worker?.vacationMode ?? false });
}

const setVacationModeSchema = z.object({ enabled: z.boolean() });

export async function setVacationMode(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const parseResult = setVacationModeSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const updated = await prisma.worker.update({
    where: { id: workerId },
    data: { vacationMode: parseResult.data.enabled },
  });

  res.status(200).json({ vacationMode: updated.vacationMode });
}

const WEEK_LABELS = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const MONTH_LABELS = ['W1', 'W2', 'W3', 'W4'];
const MONTH_ABBR = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

function normalizedBars(sums: number[]): number[] {
  const max = Math.max(...sums, 0);
  if (max <= 0) return sums.map(() => 0);
  return sums.map((s) => s / max);
}

type EarningRow = {
  amount: number;
  when: Date;
  title: string;
};

function toTransactions(rows: EarningRow[]) {
  return rows.map((r) => ({
    title: r.title,
    amount: r.amount,
    when: r.when.toISOString(),
  }));
}

export async function getEarnings(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = requireWorker(req, res);
  if (!workerId) return;

  const bookings = await prisma.booking.findMany({
    where: { workerId, status: 'COMPLETED', finalAmount: { not: null } },
    include: {
      client: { select: { fullName: true } },
      gig: { select: { title: true } },
    },
    orderBy: { updatedAt: 'desc' },
  });

  const rows: EarningRow[] = bookings.map((b) => ({
    amount: Number(b.finalAmount),
    when: b.updatedAt,
    title: `${b.gig?.title ?? (b.issueType || b.description)} · ${b.client.fullName}`,
  }));

  const now = new Date();

  // --- This Week (Mon..Sun of the current week) ---
  const weekdayMon = (now.getDay() + 6) % 7; // Mon=0..Sun=6
  const weekStart = new Date(now.getFullYear(), now.getMonth(), now.getDate() - weekdayMon);
  const weekEnd = new Date(weekStart);
  weekEnd.setDate(weekStart.getDate() + 7);
  const weekRows = rows.filter((r) => r.when >= weekStart && r.when < weekEnd);
  const weekSums = [0, 0, 0, 0, 0, 0, 0];
  for (const r of weekRows) weekSums[(r.when.getDay() + 6) % 7] += r.amount;

  // --- This Month (bucketed into 4 week-of-month buckets) ---
  const monthRows = rows.filter(
    (r) => r.when.getFullYear() === now.getFullYear() && r.when.getMonth() === now.getMonth(),
  );
  const monthSums = [0, 0, 0, 0];
  for (const r of monthRows) monthSums[Math.min(3, Math.floor((r.when.getDate() - 1) / 7))] += r.amount;

  // --- All Time (totals across full history; bars trend the trailing 6 months) ---
  const allTimeLabels: string[] = [];
  const allTimeSums = [0, 0, 0, 0, 0, 0];
  for (let i = 5; i >= 0; i--) {
    const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
    allTimeLabels.push(MONTH_ABBR[d.getMonth()]);
  }
  for (const r of rows) {
    const monthDiff = (now.getFullYear() - r.when.getFullYear()) * 12 + (now.getMonth() - r.when.getMonth());
    const idx = 5 - monthDiff;
    if (idx >= 0 && idx <= 5) allTimeSums[idx] += r.amount;
  }

  const summarize = (periodRows: EarningRow[]) => {
    const totalEarned = periodRows.reduce((sum, r) => sum + r.amount, 0);
    const jobsDone = periodRows.length;
    return {
      totalEarned,
      jobsDone,
      avgPerJob: jobsDone > 0 ? totalEarned / jobsDone : 0,
    };
  };

  res.status(200).json({
    week: {
      ...summarize(weekRows),
      bars: normalizedBars(weekSums),
      labels: WEEK_LABELS,
      transactions: toTransactions(weekRows),
    },
    month: {
      ...summarize(monthRows),
      bars: normalizedBars(monthSums),
      labels: MONTH_LABELS,
      transactions: toTransactions(monthRows),
    },
    allTime: {
      ...summarize(rows),
      bars: normalizedBars(allTimeSums),
      labels: allTimeLabels,
      transactions: toTransactions(rows),
    },
  });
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

  const url = await uploadPrivateBuffer(file.buffer, 'verification_ids');

  const worker = await prisma.worker.update({
    where: { id: userId },
    data: { govIdUrl: url, verificationStatus: 'PENDING' },
  });

  res.status(200).json({ uploaded: true, verificationStatus: worker.verificationStatus });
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

  const url = await uploadPrivateBuffer(file.buffer, 'verification_insurance');

  const worker = await prisma.worker.update({
    where: { id: userId },
    data: { insuranceDocUrl: url, verificationStatus: 'PENDING' },
  });

  res.status(200).json({ uploaded: true, verificationStatus: worker.verificationStatus });
}


export async function getWorkerAvailability(req: Request, res: Response): Promise<void> {
  const { id } = req.params;
  const date = typeof req.query.date === 'string' ? req.query.date.trim() : undefined;

  if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    res.status(400).json({ error: 'date query parameter is required in YYYY-MM-DD format' });
    return;
  }

  const result = await calculateWorkerAvailability(id, date);
  if (!result.available && result.reason === 'Worker not found or unavailable') {
    res.status(404).json({ error: result.reason });
    return;
  }

  res.status(200).json(result);
}
