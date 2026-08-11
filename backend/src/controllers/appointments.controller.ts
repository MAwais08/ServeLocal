import { Response } from 'express';
import { z } from 'zod';
import { BookingStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const proposeAppointmentSchema = z.object({
  proposedStartTime: z.string().datetime(),
  proposedEndTime: z.string().datetime(),
  proposedAddress: z.string().min(3),
});

export async function proposeAppointment(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = proposeAppointmentSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: offerId } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id: offerId }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.workerId !== workerId) {
    res.status(403).json({ error: 'Only the worker who sent this offer can propose an appointment' });
    return;
  }

  if (offer.status !== 'ACCEPTED') {
    res.status(409).json({ error: 'Can only propose an appointment for an accepted offer' });
    return;
  }

  const { proposedStartTime, proposedEndTime, proposedAddress } = parseResult.data;

  const appointmentRequest = await prisma.appointmentRequest.create({
    data: {
      jobOfferId: offerId,
      proposedStartTime: new Date(proposedStartTime),
      proposedEndTime: new Date(proposedEndTime),
      proposedAddress,
    },
  });

  const [participantOneId, participantTwoId] = [offer.jobPost.clientId, workerId].sort();
  const conversation = await prisma.conversation.upsert({
    where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
    create: { participantOneId, participantTwoId },
    update: {},
  });

  await prisma.message.create({
    data: { conversationId: conversation.id, senderId: workerId, appointmentRequestId: appointmentRequest.id },
  });

  res.status(201).json(appointmentRequest);
}

export async function confirmAppointment(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const appointmentRequest = await prisma.appointmentRequest.findUnique({
    where: { id },
    include: { jobOffer: { include: { jobPost: true } } },
  });

  if (!appointmentRequest) {
    res.status(404).json({ error: 'Appointment request not found' });
    return;
  }

  const { jobOffer } = appointmentRequest;
  const { jobPost } = jobOffer;

  if (jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can confirm an appointment' });
    return;
  }

  if (appointmentRequest.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot confirm an appointment request with status ${appointmentRequest.status}` });
    return;
  }

  const alreadyConfirmed = await prisma.appointmentRequest.findFirst({
    where: { jobOfferId: jobOffer.id, status: 'CONFIRMED' },
  });
  if (alreadyConfirmed) {
    res.status(409).json({ error: 'This offer already has a confirmed appointment' });
    return;
  }

  const [confirmed, booking] = await prisma.$transaction([
    prisma.appointmentRequest.update({ where: { id }, data: { status: 'CONFIRMED' } }),
    prisma.booking.create({
      data: {
        clientId: jobPost.clientId,
        workerId: jobOffer.workerId,
        jobPostId: jobPost.id,
        scheduledAt: appointmentRequest.proposedStartTime,
        address: appointmentRequest.proposedAddress,
        description: `${jobPost.title}\n\n${jobPost.description}`,
        status: BookingStatus.ACCEPTED,
      },
    }),
  ]);

  res.status(200).json({ appointmentRequest: confirmed, booking });
}
