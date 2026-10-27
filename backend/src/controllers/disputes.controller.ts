import { Response } from 'express';
import { z } from 'zod';
import { DisputeIssue } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const createDisputeSchema = z.object({
  bookingId: z.string().uuid(),
  issueType: z.nativeEnum(DisputeIssue),
  description: z.string().trim().min(10).max(2000),
});

export function disputeLabel(number: number): string {
  return `D-${String(number).padStart(3, '0')}`;
}

// What a party may see of their own dispute: never the internal notes or assigned admin.
function serializeForParty(d: {
  id: string;
  number: number;
  bookingId: string;
  issueType: string;
  description: string;
  status: string;
  resolutionNote: string | null;
  createdAt: Date;
  resolvedAt: Date | null;
}) {
  return {
    id: d.id,
    label: disputeLabel(d.number),
    bookingId: d.bookingId,
    issueType: d.issueType,
    description: d.description,
    status: d.status,
    resolutionNote: d.resolutionNote,
    createdAt: d.createdAt,
    resolvedAt: d.resolvedAt,
  };
}

export async function createDispute(req: AuthenticatedRequest, res: Response): Promise<void> {
  const parsed = createDisputeSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Invalid input', details: parsed.error.flatten() });
    return;
  }
  const userId = req.user!.userId;
  const { bookingId, issueType, description } = parsed.data;

  const booking = await prisma.booking.findUnique({ where: { id: bookingId } });
  // Same 404 for "no such booking" and "not yours" so ids can't be probed.
  if (!booking || (booking.clientId !== userId && booking.workerId !== userId)) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }
  const open = await prisma.dispute.findFirst({
    where: { bookingId, reporterId: userId, status: { not: 'RESOLVED' } },
    select: { id: true },
  });
  if (open) {
    res.status(409).json({ error: 'You already have an open report for this booking' });
    return;
  }

  const dispute = await prisma.dispute.create({
    data: {
      bookingId,
      reporterId: userId,
      clientId: booking.clientId,
      workerId: booking.workerId,
      issueType,
      description,
      // Refund / damage / no-show reports go to the front of the queue.
      priority: ['REFUND', 'DAMAGE', 'NO_SHOW'].includes(issueType) ? 'HIGH' : 'MEDIUM',
    },
  });
  res.status(201).json(serializeForParty(dispute));
}

export async function listMyDisputes(req: AuthenticatedRequest, res: Response): Promise<void> {
  const disputes = await prisma.dispute.findMany({
    where: { reporterId: req.user!.userId },
    orderBy: { createdAt: 'desc' },
    take: 100,
  });
  res.json({ disputes: disputes.map(serializeForParty) });
}
