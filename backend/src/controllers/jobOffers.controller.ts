import { Response } from 'express';
import { z } from 'zod';
import { Prisma } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { VISIBLE_SUBSCRIPTION_STATUSES } from './workers.controller';
import { notify } from '../services/notifications.service';

const sendOfferSchema = z.object({
  price: z.number().positive().max(99999999.99),
  estimatedMinutes: z.number().int().positive(),
  message: z.string().min(1).max(1000),
});

export async function sendOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const workerId = req.user?.userId;
  if (!workerId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = sendOfferSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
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
    res.status(403).json({ error: 'Only verified, active workers can send offers' });
    return;
  }

  const { id: jobPostId } = req.params;
  const jobPost = await prisma.jobPost.findUnique({ where: { id: jobPostId } });

  if (!jobPost) {
    res.status(404).json({ error: 'Job post not found' });
    return;
  }

  if (jobPost.status !== 'ACTIVE') {
    res.status(409).json({ error: `Cannot send an offer on a job post with status ${jobPost.status}` });
    return;
  }

  if (jobPost.budgetMode === 'SET_RANGE') {
    if (jobPost.budgetMin !== null && parseResult.data.price < Number(jobPost.budgetMin)) {
      res.status(400).json({ error: `Offer price cannot be less than $${jobPost.budgetMin}` });
      return;
    }
    if (jobPost.budgetMax !== null && parseResult.data.price > Number(jobPost.budgetMax)) {
      res.status(400).json({ error: `Offer price cannot be greater than $${jobPost.budgetMax}` });
      return;
    }
  }

  const [participantOneId, participantTwoId] = [jobPost.clientId, workerId].sort();
  const conversation = await prisma.conversation.upsert({
    where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
    create: { participantOneId, participantTwoId },
    update: {},
  });

  let offer;
  try {
    offer = await prisma.jobOffer.create({
      data: { jobPostId, workerId, ...parseResult.data },
    });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
      res.status(409).json({ error: 'You have already sent an offer on this job post' });
      return;
    }
    throw error;
  }

  await prisma.message.create({
    data: { conversationId: conversation.id, senderId: workerId, jobOfferId: offer.id },
  });

  void notify(jobPost.clientId, {
    type: 'job_offer_received',
    title: 'New offer on your job',
    body: `A pro offered ${offer.price} for "${jobPost.title}".`,
    data: { jobPostId, offerId: offer.id },
  });

  res.status(201).json(offer);
}

export async function acceptOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can accept an offer' });
    return;
  }

  if (offer.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot accept an offer with status ${offer.status}` });
    return;
  }

  const [participantOneId, participantTwoId] = [userId, offer.workerId].sort();

  const updatedOffer = await prisma.$transaction(async (tx) => {
    const updated = await tx.jobOffer.update({ where: { id }, data: { status: 'ACCEPTED' } });

    await tx.jobOffer.updateMany({
      where: { jobPostId: offer.jobPostId, id: { not: id }, status: 'PENDING' },
      data: { status: 'DECLINED' },
    });

    await tx.jobPost.update({ where: { id: offer.jobPostId }, data: { status: 'FILLED' } });

    const conversation = await tx.conversation.upsert({
      where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
      create: { participantOneId, participantTwoId },
      update: {},
    });

    const quote = await tx.quote.create({
      data: {
        conversationId: conversation.id,
        jobPostId: offer.jobPostId,
        senderRole: 'WORKER',
        senderId: offer.workerId,
        price: offer.price,
        message: offer.message,
        // The client has just accepted this price; the quote is the booking handoff, not a second question.
        status: 'ACCEPTED',
      },
    });

    await tx.message.create({
      data: { conversationId: conversation.id, senderId: offer.workerId, quoteId: quote.id },
    });

    return updated;
  });

  void notify(offer.workerId, {
    type: 'job_offer_accepted',
    title: 'Your offer was accepted',
    body: `The client accepted your offer for "${offer.jobPost.title}".`,
    data: { jobPostId: offer.jobPostId, offerId: offer.id },
  });

  res.status(200).json(updatedOffer);
}

export async function declineOffer(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const offer = await prisma.jobOffer.findUnique({ where: { id }, include: { jobPost: true } });

  if (!offer) {
    res.status(404).json({ error: 'Offer not found' });
    return;
  }

  if (offer.jobPost.clientId !== userId) {
    res.status(403).json({ error: 'Only the client who posted this job can decline an offer' });
    return;
  }

  if (offer.status !== 'PENDING') {
    res.status(409).json({ error: `Cannot decline an offer with status ${offer.status}` });
    return;
  }

  const updated = await prisma.jobOffer.update({ where: { id }, data: { status: 'DECLINED' } });

  res.status(200).json(updated);
}
