import { Response } from 'express';
import { prisma } from '../lib/prisma';
import { AdminRequest } from '../middleware/adminAuth';

const FLAT_FEE = 5; // USD per month, same figure the revenue endpoints use
const DAY_MS = 24 * 60 * 60 * 1000;

// Month-over-month change from createdAt history. Null when last month had nothing to compare to.
function trend(thisMonth: number, lastMonth: number): number | null {
  if (lastMonth === 0) return null;
  return Math.round(((thisMonth - lastMonth) / lastMonth) * 100);
}

export async function getDashboard(_req: AdminRequest, res: Response): Promise<void> {
  const now = new Date();
  const monthStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1));
  const lastMonthStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - 1, 1));
  const weekStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() - 6));

  const [
    totalWorkers,
    totalClients,
    activeSubscribers,
    totalBookings,
    pendingVerifications,
    openDisputes,
    trialsExpiring,
    workersThisMonth,
    workersLastMonth,
    bookingsThisMonth,
    bookingsLastMonth,
    weekBookings,
    statusGroups,
    recent,
  ] = await Promise.all([
    prisma.worker.count(),
    prisma.client.count(),
    prisma.worker.count({ where: { subscriptionStatus: 'ACTIVE' } }),
    prisma.booking.count(),
    prisma.worker.count({ where: { verificationStatus: 'PENDING' } }),
    prisma.dispute.count({ where: { status: { not: 'RESOLVED' } } }),
    prisma.worker.count({
      where: { subscriptionStatus: 'TRIALING', currentPeriodEnd: { lte: new Date(now.getTime() + 7 * DAY_MS) } },
    }),
    prisma.worker.count({ where: { createdAt: { gte: monthStart } } }),
    prisma.worker.count({ where: { createdAt: { gte: lastMonthStart, lt: monthStart } } }),
    prisma.booking.count({ where: { createdAt: { gte: monthStart } } }),
    prisma.booking.count({ where: { createdAt: { gte: lastMonthStart, lt: monthStart } } }),
    prisma.booking.findMany({ where: { createdAt: { gte: weekStart } }, select: { createdAt: true } }),
    prisma.booking.groupBy({ by: ['status'], _count: { _all: true }, where: { status: { in: ['COMPLETED', 'CANCELLED'] } } }),
    prisma.auditLog.findMany({
      orderBy: { createdAt: 'desc' },
      take: 10,
      select: { id: true, action: true, targetType: true, targetId: true, createdAt: true, admin: { select: { email: true } } },
    }),
  ]);

  const perDay = new Map<string, number>();
  for (let i = 0; i < 7; i++) perDay.set(new Date(weekStart.getTime() + i * DAY_MS).toISOString().slice(0, 10), 0);
  for (const b of weekBookings) {
    const key = b.createdAt.toISOString().slice(0, 10);
    perDay.set(key, (perDay.get(key) ?? 0) + 1);
  }

  const completed = statusGroups.find((g) => g.status === 'COMPLETED')?._count._all ?? 0;
  const cancelled = statusGroups.find((g) => g.status === 'CANCELLED')?._count._all ?? 0;
  const finished = completed + cancelled;

  res.json({
    totals: {
      workers: totalWorkers,
      clients: totalClients,
      activeSubscribers,
      mrr: activeSubscribers * FLAT_FEE,
      bookings: totalBookings,
    },
    attention: { pendingVerifications, openDisputes, trialsExpiring },
    bookingsByDay: [...perDay].map(([date, count]) => ({ date, count })),
    completionRate: {
      completedPct: finished ? Math.round((completed / finished) * 100) : null,
      cancelledPct: finished ? Math.round((cancelled / finished) * 100) : null,
    },
    // No trend for subscriptions: there is no history table to compare against.
    trends: {
      workers: trend(workersThisMonth, workersLastMonth),
      bookings: trend(bookingsThisMonth, bookingsLastMonth),
    },
    recentActivity: recent.map((r) => ({
      id: r.id,
      action: r.action,
      targetType: r.targetType,
      targetId: r.targetId,
      actor: r.admin?.email ?? null,
      createdAt: r.createdAt,
    })),
  });
}
