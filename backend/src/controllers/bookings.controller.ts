import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { BookingStatus, Prisma } from '@prisma/client';

const createBookingSchema = z.object({
  workerId: z.string().optional(),
  scheduledAt: z.string(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().url().optional(),
  finalAmount: z.union([z.number(), z.string()]).optional(),
  quoteId: z.string().uuid().optional(),
  gigId: z.string().uuid().optional(),
});

const completeBookingSchema = z.object({
  finalAmount: z.number().positive().max(99999999.99),
  cashConfirmed: z.boolean(),
});

export async function createBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = createBookingSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { scheduledAt, address, description, photoUrl, quoteId } = parseResult.data;

  if (quoteId) {
    const quote = await prisma.quote.findUnique({ where: { id: quoteId }, include: { conversation: true } });

    if (!quote) {
      res.status(404).json({ error: 'Quote not found' });
      return;
    }

    const { conversation } = quote;
    if (conversation.participantOneId !== clientId && conversation.participantTwoId !== clientId) {
      res.status(403).json({ error: 'You do not have access to this quote' });
      return;
    }

    if (quote.status !== 'ACCEPTED') {
      res.status(409).json({ error: `Cannot book from a quote with status ${quote.status}` });
      return;
    }

    const workerId = conversation.participantOneId === clientId ? conversation.participantTwoId : conversation.participantOneId;
    const worker = await prisma.worker.findUnique({ where: { id: workerId } });
    if (!worker) {
      res.status(400).json({ error: 'The other participant in this conversation is not a worker' });
      return;
    }

    try {
      const booking = await prisma.booking.create({
        data: {
          clientId,
          workerId: worker.id,
          gigId: quote.gigId,
          jobPostId: quote.jobPostId,
          quoteId: quote.id,
          scheduledAt: new Date(scheduledAt),
          address,
          description,
          photoUrl,
          finalAmount: quote.price,
          status: BookingStatus.PENDING,
        },
        include: { worker: true, client: true },
      });

      res.status(201).json({ ...booking, finalAmount: booking.finalAmount ? booking.finalAmount.toString() : null });
    } catch (error) {
      if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
        res.status(409).json({ error: 'This quote has already been booked' });
        return;
      }
      throw error;
    }
    return;
  }

  const { workerId, finalAmount, gigId } = parseResult.data;
  if (!workerId) {
    res.status(400).json({ error: { workerId: ['Required'] } });
    return;
  }

  // findUnique, not findFirst — workerId is the primary key, and the quote
  // branch above already looks the same worker up this way. A suspended worker
  // is reported as not-found rather than 403 so the response never confirms the
  // account exists, matching GET /api/workers/profile/:userId.
  const worker = await prisma.worker.findUnique({ where: { id: workerId } });
  if (!worker || worker.suspended) {
    res.status(404).json({ error: 'No worker profile found for this workerId' });
    return;
  }

  if (worker.id === clientId) {
    res.status(400).json({ error: 'You cannot book yourself' });
    return;
  }

  if (gigId) {
    const gig = await prisma.gig.findUnique({ where: { id: gigId } });
    if (!gig) {
      res.status(404).json({ error: 'Gig not found' });
      return;
    }
    if (gig.workerId !== worker.id) {
      res.status(400).json({ error: 'This gig does not belong to the worker being booked' });
      return;
    }
  }

  const amountVal = finalAmount !== undefined && finalAmount !== null ? parseFloat(finalAmount.toString()) : undefined;

  const booking = await prisma.booking.create({
    data: {
      clientId,
      workerId: worker.id,
      gigId,
      scheduledAt: new Date(scheduledAt),
      address,
      description,
      photoUrl,
      finalAmount: amountVal !== undefined && !isNaN(amountVal) ? amountVal : worker.visitFee,
      status: BookingStatus.PENDING,
    },
    include: {
      worker: true,
      client: true,
    },
  });

  const responseData = {
    ...booking,
    finalAmount: booking.finalAmount ? booking.finalAmount.toString() : null,
  };

  res.status(201).json(responseData);
}

function serializeBooking(b: any) {
  const clientReviews = b.client?.reviewsReceived ?? [];
  const clientAvgRating = clientReviews.length > 0
    ? Number((clientReviews.reduce((sum: number, r: { rating: number }) => sum + r.rating, 0) / clientReviews.length).toFixed(1))
    : null;
  const clientReviewCount = clientReviews.length;

  return {
    ...b,
    finalAmount: b.finalAmount != null ? b.finalAmount.toString() : null,
    worker: b.worker
      ? { ...b.worker, visitFee: b.worker.visitFee != null ? b.worker.visitFee.toString() : null }
      : null,
    client: b.client
      ? {
          ...b.client,
          avgRating: clientAvgRating,
          reviewCount: clientReviewCount,
        }
      : null,
    clientRating: clientAvgRating,
    clientReviewCount: clientReviewCount,
  };
}

export async function listMyBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusParam = typeof req.query.status === 'string' ? req.query.status.toLowerCase() : undefined;
  const statusGroup = statusParam === 'past' ? 'past' : (statusParam === 'all' ? 'all' : 'upcoming');

  const whereClause: any = { clientId };
  if (statusGroup === 'past') {
    whereClause.status = { in: ['COMPLETED', 'CANCELLED'] };
  } else if (statusGroup === 'upcoming') {
    whereClause.status = { in: ['PENDING', 'ACCEPTED', 'IN_PROGRESS'] };
  }

  const orderByClause: any = statusGroup === 'past'
    ? [{ updatedAt: 'desc' }, { createdAt: 'desc' }, { scheduledAt: 'desc' }]
    : (statusGroup === 'upcoming'
        ? [{ scheduledAt: 'asc' }, { createdAt: 'asc' }]
        : [{ updatedAt: 'desc' }, { createdAt: 'desc' }]);

  const bookings = await prisma.booking.findMany({
    where: whereClause,
    include: {
      worker: true,
      client: {
        include: {
          reviewsReceived: {
            select: { rating: true },
          },
        },
      },
      reviews: true,
      workerReviews: true,
    },
    orderBy: orderByClause,
  });

  const serialized = bookings.map(serializeBooking);

  res.status(200).json({ bookings: serialized });
}

export async function listWorkerJobs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusParam = typeof req.query.status === 'string' ? req.query.status.toLowerCase() : undefined;
  const statusGroup = statusParam === 'pending' || statusParam === 'completed' || statusParam === 'past' || statusParam === 'all'
    ? statusParam
    : 'upcoming';

  const whereClause: any = { workerId };
  if (statusGroup === 'pending') {
    whereClause.status = { in: ['PENDING'] };
  } else if (statusGroup === 'upcoming') {
    whereClause.status = { in: ['ACCEPTED', 'IN_PROGRESS'] };
  } else if (statusGroup === 'completed' || statusGroup === 'past') {
    whereClause.status = { in: ['COMPLETED', 'CANCELLED'] };
  }

  const orderByClause: any = (statusGroup === 'completed' || statusGroup === 'past')
    ? [{ updatedAt: 'desc' }, { createdAt: 'desc' }, { scheduledAt: 'desc' }]
    : (statusGroup === 'all'
        ? [{ updatedAt: 'desc' }, { createdAt: 'desc' }]
        : [{ scheduledAt: 'asc' }, { createdAt: 'asc' }]);

  const bookings = await prisma.booking.findMany({
    where: whereClause,
    include: {
      worker: true,
      client: {
        include: {
          reviewsReceived: {
            select: { rating: true },
          },
        },
      },
      reviews: true,
      workerReviews: true,
    },
    orderBy: orderByClause,
  });

  const serialized = bookings.map(serializeBooking);

  res.status(200).json({ bookings: serialized });
}

export async function getBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({
    where: { id },
    include: {
      worker: true,
      client: {
        include: {
          reviewsReceived: {
            select: { rating: true },
          },
        },
      },
      reviews: true,
      workerReviews: true,
    },
  });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== userId && booking.workerId !== userId) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  res.status(200).json(serializeBooking(booking));
}

export async function cancelBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who made this booking can cancel it' });
    return;
  }

  if (booking.status !== 'PENDING' && booking.status !== 'ACCEPTED') {
    res.status(409).json({ error: `Cannot cancel a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'CANCELLED' },
    include: { worker: true, client: true },
  });

  res.status(200).json(updated);
}

export async function acceptBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can accept this booking' });
    return;
  }

  if (booking.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot accept a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'ACCEPTED' },
    include: { worker: true, client: true },
  });
  const serialized = {
    ...updated,
    status: 'CONFIRMED',
    finalAmount: updated.finalAmount ? updated.finalAmount.toString() : null,
  };

  res.status(200).json(serialized);
}


export async function declineBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can decline this booking' });
    return;
  }

  if (booking.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot decline a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'CANCELLED' },
    include: { worker: true, client: true },
  });

  res.status(200).json(updated);
}

export async function completeBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = completeBookingSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { finalAmount, cashConfirmed } = parseResult.data;

  if (!cashConfirmed) {
    res.status(400).json({ error: 'Cash payment must be confirmed to complete a job' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can complete this booking' });
    return;
  }

  if (booking.status !== 'ACCEPTED' && booking.status !== 'IN_PROGRESS') {
    res.status(409).json({ error: `Cannot complete a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'COMPLETED', finalAmount, cashConfirmed },
    include: {
      worker: true,
      client: {
        include: {
          reviewsReceived: {
            select: { rating: true },
          },
        },
      },
      reviews: true,
      workerReviews: true,
    },
  });

  const acceptedOffer = await prisma.jobOffer.findFirst({
    where: {
      workerId: booking.workerId,
      status: 'ACCEPTED',
      jobPost: { clientId: booking.clientId, status: { in: ['FILLED', 'IN_PROGRESS', 'ACTIVE'] } },
    },
    select: { jobPostId: true },
  });

  if (acceptedOffer) {
    await prisma.jobPost.update({
      where: { id: acceptedOffer.jobPostId },
      data: { status: 'COMPLETED' },
    });
  }

  res.status(200).json(serializeBooking(updated));
}

const rescheduleSchema = z.object({
  proposedAt: z.string(),
});

export async function rescheduleBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = rescheduleSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { proposedAt } = parseResult.data;
  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.workerId !== userId) {
    res.status(403).json({ error: 'Only the assigned worker can propose a reschedule' });
    return;
  }

  if (booking.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot reschedule a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { proposedAt: new Date(proposedAt) },
    include: { worker: true, client: true },
  });

  res.status(200).json(updated);
}

export async function acceptRescheduleBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== userId) {
    res.status(403).json({ error: 'Only the client can accept a reschedule proposal' });
    return;
  }

  if (booking.status !== 'PENDING' || !booking.proposedAt) {
    res.status(409).json({ error: 'No active reschedule proposal found on this booking' });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: {
      scheduledAt: booking.proposedAt,
      proposedAt: null,
      status: 'ACCEPTED',
    },
    include: { worker: true, client: true },
  });

  res.status(200).json(updated);
}

export async function declineRescheduleBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const booking = await prisma.booking.findUnique({ where: { id } });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== userId) {
    res.status(403).json({ error: 'Only the client can decline a reschedule proposal' });
    return;
  }

  if (booking.status !== 'PENDING' || !booking.proposedAt) {
    res.status(409).json({ error: 'No active reschedule proposal found on this booking' });
    return;
  }

  // Decline just the proposed time: drop the proposal, leave status and the
  // original scheduledAt as they were so the booking stays live.
  const updated = await prisma.booking.update({
    where: { id },
    data: { proposedAt: null },
    include: { worker: true, client: true },
  });

  res.status(200).json(updated);
}

