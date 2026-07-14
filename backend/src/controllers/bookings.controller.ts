import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { BookingStatus } from '@prisma/client';

const createBookingSchema = z.object({
  workerId: z.string().uuid(),
  scheduledAt: z.string().datetime(),
  address: z.string().min(3),
  description: z.string().min(3),
  photoUrl: z.string().url().optional(),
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

  const { workerId, scheduledAt, address, description, photoUrl } = parseResult.data;

  const workerProfile = await prisma.workerProfile.findUnique({ where: { userId: workerId } });
  if (!workerProfile) {
    res.status(404).json({ error: 'No worker profile found for this workerId' });
    return;
  }

  if (workerId === clientId) {
    res.status(400).json({ error: 'You cannot book yourself' });
    return;
  }

  const booking = await prisma.booking.create({
    data: {
      clientId,
      workerId,
      scheduledAt: new Date(scheduledAt),
      address,
      description,
      photoUrl,
    },
  });

  res.status(201).json(booking);
}

export async function listMyBookings(req: AuthenticatedRequest, res: Response): Promise<void> {
  const clientId = req.user?.userId;
  if (!clientId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusGroup = req.query.status === 'past' ? 'past' : 'upcoming';
  const statuses: BookingStatus[] =
    statusGroup === 'upcoming' ? ['PENDING', 'CONFIRMED'] : ['COMPLETED', 'CANCELLED'];

  const bookings = await prisma.booking.findMany({
    where: { clientId, status: { in: statuses } },
    orderBy: { scheduledAt: statusGroup === 'upcoming' ? 'asc' : 'desc' },
  });

  res.status(200).json({ bookings });
}

export async function listWorkerJobs(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const statusParam = req.query.status;
  const statusGroup = statusParam === 'pending' || statusParam === 'completed' ? statusParam : 'upcoming';
  const statuses: BookingStatus[] =
    statusGroup === 'pending' ? ['PENDING'] : statusGroup === 'upcoming' ? ['CONFIRMED'] : ['COMPLETED', 'CANCELLED'];

  const bookings = await prisma.booking.findMany({
    where: { workerId, status: { in: statuses } },
    orderBy: { scheduledAt: statusGroup === 'completed' ? 'desc' : 'asc' },
  });

  res.status(200).json({ bookings });
}

export async function getBooking(req: AuthenticatedRequest, res: Response): Promise<void> {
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

  if (booking.clientId !== userId && booking.workerId !== userId) {
    res.status(403).json({ error: 'You do not have access to this booking' });
    return;
  }

  res.status(200).json(booking);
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

  if (booking.status !== 'PENDING' && booking.status !== 'CONFIRMED') {
    res.status(409).json({ error: `Cannot cancel a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CANCELLED' } });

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

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CONFIRMED' } });

  res.status(200).json(updated);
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

  const updated = await prisma.booking.update({ where: { id }, data: { status: 'CANCELLED' } });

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

  if (booking.status !== 'CONFIRMED') {
    res.status(409).json({ error: `Cannot complete a booking with status ${booking.status}` });
    return;
  }

  const updated = await prisma.booking.update({
    where: { id },
    data: { status: 'COMPLETED', finalAmount, cashConfirmed },
  });

  res.status(200).json(updated);
}
