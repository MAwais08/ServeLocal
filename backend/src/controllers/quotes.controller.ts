import { Response } from 'express';
import { z } from 'zod';
import { QuoteStatus } from '@prisma/client';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const sendQuoteSchema = z.object({
  price: z.number().positive().max(99999999.99),
  proposedAt: z.string().datetime().optional(),
  message: z.string().max(1000).optional(),
  gigId: z.string().uuid().optional(),
  jobPostId: z.string().uuid().optional(),
});

async function resolveSenderRole(userId: string): Promise<'CLIENT' | 'WORKER' | null> {
  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) return 'CLIENT';
  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (worker) return 'WORKER';
  return null;
}

async function resolveWorkerParticipantId(conversation: { participantOneId: string; participantTwoId: string }): Promise<string | null> {
  const workerOne = await prisma.worker.findUnique({ where: { id: conversation.participantOneId } });
  if (workerOne) return conversation.participantOneId;
  const workerTwo = await prisma.worker.findUnique({ where: { id: conversation.participantTwoId } });
  if (workerTwo) return conversation.participantTwoId;
  return null;
}

async function resolveClientParticipantId(conversation: { participantOneId: string; participantTwoId: string }): Promise<string | null> {
  const clientOne = await prisma.client.findUnique({ where: { id: conversation.participantOneId } });
  if (clientOne) return conversation.participantOneId;
  const clientTwo = await prisma.client.findUnique({ where: { id: conversation.participantTwoId } });
  if (clientTwo) return conversation.participantTwoId;
  return null;
}

export async function sendQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = sendQuoteSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id: conversationId } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id: conversationId } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const senderRole = await resolveSenderRole(userId);
  if (!senderRole) {
    res.status(404).json({ error: 'Sender account not found' });
    return;
  }

  const { price, proposedAt, message, gigId, jobPostId } = parseResult.data;

  if (gigId) {
    const gig = await prisma.gig.findUnique({ where: { id: gigId } });
    if (!gig) {
      res.status(404).json({ error: 'Gig not found' });
      return;
    }

    const workerParticipantId = await resolveWorkerParticipantId(conversation);
    if (!workerParticipantId || gig.workerId !== workerParticipantId) {
      res.status(400).json({ error: 'This gig does not belong to the worker in this conversation' });
      return;
    }
  }

  if (jobPostId) {
    const jobPost = await prisma.jobPost.findUnique({ where: { id: jobPostId } });
    if (!jobPost) {
      res.status(404).json({ error: 'Job post not found' });
      return;
    }

    const clientParticipantId = await resolveClientParticipantId(conversation);
    if (!clientParticipantId || jobPost.clientId !== clientParticipantId) {
      res.status(400).json({ error: 'This job post does not belong to the client in this conversation' });
      return;
    }
  }

  const quote = await prisma.$transaction(async (tx) => {
    await tx.quote.updateMany({
      where: {
        conversationId,
        status: { in: [QuoteStatus.PENDING, QuoteStatus.ACCEPTED] },
        booking: { is: null },
        gigId: gigId ?? null,
        jobPostId: jobPostId ?? null,
      },
      data: { status: QuoteStatus.SUPERSEDED },
    });

    const created = await tx.quote.create({
      data: {
        conversationId,
        gigId,
        jobPostId,
        senderRole,
        senderId: userId,
        price,
        proposedAt: proposedAt ? new Date(proposedAt) : undefined,
        message,
      },
    });

    await tx.message.create({
      data: { conversationId, senderId: userId, quoteId: created.id },
    });

    return created;
  });

  res.status(201).json({ ...quote, price: quote.price.toString() });
}

export async function acceptQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const quote = await prisma.quote.findUnique({ where: { id }, include: { conversation: true } });

  if (!quote) {
    res.status(404).json({ error: 'Quote not found' });
    return;
  }

  const { conversation } = quote;
  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this quote' });
    return;
  }

  if (quote.senderId === userId) {
    res.status(400).json({ error: 'You cannot accept your own quote' });
    return;
  }

  if (quote.status !== QuoteStatus.PENDING) {
    res.status(409).json({ error: `Cannot accept a quote with status ${quote.status}` });
    return;
  }

  const updated = await prisma.quote.update({ where: { id }, data: { status: QuoteStatus.ACCEPTED } });

  res.status(200).json({ ...updated, price: updated.price.toString() });
}

export async function declineQuote(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const quote = await prisma.quote.findUnique({ where: { id }, include: { conversation: true } });

  if (!quote) {
    res.status(404).json({ error: 'Quote not found' });
    return;
  }

  const { conversation } = quote;
  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this quote' });
    return;
  }

  if (quote.senderId === userId) {
    res.status(400).json({ error: 'You cannot decline your own quote' });
    return;
  }

  if (quote.status !== QuoteStatus.PENDING) {
    res.status(409).json({ error: `Cannot decline a quote with status ${quote.status}` });
    return;
  }

  const updated = await prisma.quote.update({ where: { id }, data: { status: QuoteStatus.DECLINED } });

  res.status(200).json({ ...updated, price: updated.price.toString() });
}
