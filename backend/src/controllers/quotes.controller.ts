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
  }

  if (jobPostId) {
    const jobPost = await prisma.jobPost.findUnique({ where: { id: jobPostId } });
    if (!jobPost) {
      res.status(404).json({ error: 'Job post not found' });
      return;
    }
  }

  const quote = await prisma.$transaction(async (tx) => {
    await tx.quote.updateMany({
      where: { conversationId, status: { in: [QuoteStatus.PENDING, QuoteStatus.ACCEPTED] } },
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
