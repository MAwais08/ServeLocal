import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { BookingStatus, Prisma } from '@prisma/client';
import { notify } from '../services/notifications.service';
import { uploadBuffer } from '../services/cloudinary.service';
import { validateBookingSchedule, zoneOffsetMinutes } from '../services/booking-validation.service';

const createBookingSchema = z.object({
  workerId: z.string().optional(),
  scheduledAt: z.string(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().optional(),
  finalAmount: z.union([z.number(), z.string()]).optional(),
  quoteId: z.string().uuid().optional(),
  gigId: z.string().uuid().optional(),
  issueType: z.string().optional(),
  accessNotes: z.string().optional(),
  timeZone: z.string().optional(),
});

const completeBookingSchema = z.object({
  finalAmount: z.number().positive().max(99999999.99),
  cashConfirmed: z.boolean(),
});

// Only what the other party may see — never passwordHash, firebaseUid, email,
// verification documents or Stripe ids. Phone is stripped in serializeBooking
// unless the booking is live.
const bookingInclude = {
  worker: {
    select: { id: true, fullName: true, avatarUrl: true, trade: true, location: true, visitFee: true, phone: true, timeZone: true },
  },
  client: {
    select: {
      id: true,
      fullName: true,
      avatarUrl: true,
      location: true,
      phone: true,
      reviewsReceived: { select: { rating: true } },
    },
  },
  reviews: true,
  workerReviews: true,
} satisfies Prisma.BookingInclude;

const PHONE_VISIBLE_STATUSES: BookingStatus[] = ['ACCEPTED', 'IN_PROGRESS'];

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

  const { scheduledAt, address, description, photoUrl, quoteId, issueType, accessNotes, timeZone } = parseResult.data;
  const scheduledDate = new Date(scheduledAt);
  if (isNaN(scheduledDate.getTime())) {
    res.status(400).json({ error: 'Invalid scheduledAt date format' });
    return;
  }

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

    const valResult = await validateBookingSchedule(worker, scheduledDate);
    if (!valResult.valid) {
      res.status(valResult.status).json({ error: valResult.message });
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
          scheduledAt: scheduledDate,
          address,
          description,
          photoUrl,
          issueType,
          accessNotes,
          timeZone,
          finalAmount: quote.price,
          status: BookingStatus.PENDING,
        },
        include: bookingInclude,
      });

      void notify(booking.workerId, { type: 'booking_requested', title: 'New booking request', body: `${booking.client.fullName} requested a booking.`, data: { bookingId: booking.id } });
      res.status(201).json(serializeBooking(booking, clientId));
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

  const valResult = await validateBookingSchedule(worker, scheduledDate);
  if (!valResult.valid) {
    res.status(valResult.status).json({ error: valResult.message });
    return;
  }

  let determinedPrice = worker.visitFee;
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
    determinedPrice = gig.price;
  }

  const booking = await prisma.booking.create({
    data: {
      clientId,
      workerId: worker.id,
      gigId,
      scheduledAt: scheduledDate,
      address,
      description,
      photoUrl,
      issueType,
      accessNotes,
      timeZone,
      finalAmount: determinedPrice,
      status: BookingStatus.PENDING,
    },
    include: bookingInclude,
  });

  void notify(booking.workerId, { type: 'booking_requested', title: 'New booking request', body: `${booking.client.fullName} requested a booking.`, data: { bookingId: booking.id } });
  res.status(201).json(serializeBooking(booking, clientId));
}

// shortcut: "area" = the address minus its first comma-separated part (the street);
// replace with structured address fields once addresses are geocoded.
function areaOnly(address: string): string {
  const parts = address.split(',').map((p) => p.trim()).filter(Boolean);
  return parts.length > 1 ? parts.slice(1).join(', ') : 'Shared after you accept';
}

// viewerId: the requesting user. A worker sees only the area of a booking
// they haven't accepted yet — the client is promised that in the app.
function serializeBooking(b: any, viewerId?: string) {
  const clientReviews = b.client?.reviewsReceived ?? [];
  const clientAvgRating = clientReviews.length > 0
    ? Number((clientReviews.reduce((sum: number, r: { rating: number }) => sum + r.rating, 0) / clientReviews.length).toFixed(1))
    : null;
  const clientReviewCount = clientReviews.length;
  const showPhone = PHONE_VISIBLE_STATUSES.includes(b.status);
  const hideStreet = b.status === 'PENDING' && viewerId !== undefined && viewerId === b.workerId;

  return {
    ...b,
    address: hideStreet ? areaOnly(b.address) : b.address,
    finalAmount: b.finalAmount != null ? b.finalAmount.toString() : null,
    worker: b.worker
      ? {
          ...b.worker,
          phone: showPhone ? b.worker.phone : null,
          visitFee: b.worker.visitFee != null ? b.worker.visitFee.toString() : null,
        }
      : null,
    client: b.client
      ? {
          ...b.client,
          phone: showPhone ? b.client.phone : null,
          avgRating: clientAvgRating,
          reviewCount: clientReviewCount,
        }
      : null,
    clientRating: clientAvgRating,
    clientReviewCount: clientReviewCount,
    // Lets the app show the time as the worker's clock reads it, in any phone zone.
    zoneOffsetMinutes: b.scheduledAt ? zoneOffsetMinutes(new Date(b.scheduledAt), b.timeZone ?? b.worker?.timeZone) : null,
  };
}

// Lists are paged (newest/soonest first); default 50, max 100. hasMore tells the app to offer "load more".
function pageParams(query: Record<string, unknown>): { skip: number; take: number; page: number } {
  const page = Math.max(1, Number.parseInt(String(query.page ?? '1'), 10) || 1);
  const limit = Math.min(100, Math.max(1, Number.parseInt(String(query.limit ?? '50'), 10) || 50));
  return { skip: (page - 1) * limit, take: limit + 1, page };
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

  const { skip, take } = pageParams(req.query);
  const rows = await prisma.booking.findMany({
    where: whereClause,
    include: bookingInclude,
    orderBy: orderByClause,
    skip,
    take,
  });
  const hasMore = rows.length === take;
  const serialized = rows.slice(0, take - 1).map((b) => serializeBooking(b, clientId));

  res.status(200).json({ bookings: serialized, hasMore });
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

  const { skip, take } = pageParams(req.query);
  const rows = await prisma.booking.findMany({
    where: whereClause,
    include: bookingInclude,
    orderBy: orderByClause,
    skip,
    take,
  });
  const hasMore = rows.length === take;
  const serialized = rows.slice(0, take - 1).map((b) => serializeBooking(b, workerId));

  res.status(200).json({ bookings: serialized, hasMore });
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
    include: bookingInclude,
  });

  if (!booking) {
    res.status(404).json({ error: 'Booking not found' });
    return;
  }

  if (booking.clientId !== userId && booking.workerId !== userId) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  res.status(200).json(serializeBooking(booking, userId));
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
    data: { status: 'CANCELLED', cancelledBy: 'CLIENT' },
    include: bookingInclude,
  });

  void notify(updated.workerId, { type: 'booking_cancelled', title: 'Booking cancelled', body: `${updated.client.fullName} cancelled the booking.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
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
    include: bookingInclude,
  });
  const serialized = { ...serializeBooking(updated, userId), status: 'CONFIRMED' };

  void notify(updated.clientId, { type: 'booking_accepted', title: 'Booking accepted', body: `${updated.worker.fullName} accepted your booking.`, data: { bookingId: updated.id } });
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
    data: { status: 'CANCELLED', cancelledBy: 'WORKER' },
    include: bookingInclude,
  });

  void notify(updated.clientId, { type: 'booking_declined', title: 'Booking declined', body: `${updated.worker.fullName} can't take this booking.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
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
    include: bookingInclude,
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

  void notify(updated.clientId, { type: 'booking_completed', title: 'Job completed', body: `${updated.worker.fullName} marked your job complete. Leave a review.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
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

  const proposedDate = new Date(proposedAt);
  if (isNaN(proposedDate.getTime())) {
    res.status(400).json({ error: 'Invalid proposedAt date format' });
    return;
  }

  const worker = await prisma.worker.findUnique({ where: { id: booking.workerId } });
  if (!worker) {
    res.status(404).json({ error: 'Worker not found' });
    return;
  }

  const valResult = await validateBookingSchedule(worker, proposedDate, { excludeBookingId: booking.id });
  if (!valResult.valid) {
    res.status(valResult.status).json({ error: valResult.message });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { proposedAt: new Date(proposedAt) },
    include: bookingInclude,
  });

  void notify(updated.clientId, { type: 'booking_reschedule_proposed', title: 'New time proposed', body: `${updated.worker.fullName} proposed a different time for your booking.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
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
    include: bookingInclude,
  });

  void notify(updated.workerId, { type: 'booking_reschedule_accepted', title: 'New time accepted', body: `${updated.client.fullName} accepted your proposed time.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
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
    include: bookingInclude,
  });

  void notify(updated.workerId, { type: 'booking_reschedule_declined', title: 'Reschedule declined', body: `${updated.client.fullName} kept the original time.`, data: { bookingId: updated.id } });
  res.status(200).json(serializeBooking(updated, userId));
}


export async function startBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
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
    res.status(403).json({ error: 'Only the assigned worker can start this booking' });
    return;
  }

  if (booking.status !== 'ACCEPTED') {
    res.status(409).json({ error: `Cannot start a booking with status ${booking.status}` });
    return;
  }

  // Not earlier than 1 hour before scheduledAt
  const now = new Date();
  const earliestStart = new Date(booking.scheduledAt.getTime() - 60 * 60 * 1000);
  if (now < earliestStart) {
    res.status(400).json({ error: 'Cannot start job earlier than 1 hour before scheduled time' });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'IN_PROGRESS' },
    include: bookingInclude,
  });

  void notify(updated.clientId, {
    type: 'booking_started',
    title: 'Job started',
    body: `${updated.worker.fullName} started your job.`,
    data: { bookingId: updated.id },
  });

  res.status(200).json(serializeBooking(updated, userId));
}

export async function uploadBookingPhoto(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as AuthenticatedRequest & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const url = await uploadBuffer(file.buffer, 'booking-photos');
  res.status(201).json({ url, photoUrl: url });
}
