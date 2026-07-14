import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';

const startConversationSchema = z.object({
  otherUserId: z.string().uuid(),
});

export async function startConversation(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = startConversationSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { otherUserId } = parseResult.data;

  if (otherUserId === userId) {
    res.status(400).json({ error: 'You cannot start a conversation with yourself' });
    return;
  }

  if (req.user?.role === 'ADMIN') {
    res.status(400).json({ error: 'Admin accounts cannot participate in chat conversations' });
    return;
  }

  const otherUser = await prisma.user.findUnique({ where: { id: otherUserId }, select: { id: true, role: true } });
  if (!otherUser) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  if (otherUser.role === 'ADMIN') {
    res.status(400).json({ error: 'Admin accounts cannot participate in chat conversations' });
    return;
  }

  // Conversations are undirected: sorting the pair into a canonical order
  // before the upsert is what makes the unique constraint work regardless of
  // which participant calls this endpoint first.
  const [participantOneId, participantTwoId] = [userId, otherUserId].sort();

  const conversation = await prisma.conversation.upsert({
    where: { participantOneId_participantTwoId: { participantOneId, participantTwoId } },
    create: { participantOneId, participantTwoId },
    update: {},
  });

  res.status(200).json(conversation);
}

export async function listConversations(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const conversations = await prisma.conversation.findMany({
    where: { OR: [{ participantOneId: userId }, { participantTwoId: userId }] },
    include: {
      participantOne: {
        select: { id: true, fullName: true, avatarUrl: true, workerProfile: { select: { trade: true } } },
      },
      participantTwo: {
        select: { id: true, fullName: true, avatarUrl: true, workerProfile: { select: { trade: true } } },
      },
      messages: { orderBy: { createdAt: 'desc' }, take: 1, include: { jobOffer: true, appointmentRequest: true } },
      _count: { select: { messages: { where: { senderId: { not: userId }, readAt: null } } } },
    },
  });

  const result = conversations
    .map((c) => {
      const other = c.participantOneId === userId ? c.participantTwo : c.participantOne;
      const lastMessage = c.messages[0] ?? null;
      return {
        id: c.id,
        otherParticipant: {
          id: other.id,
          fullName: other.fullName,
          avatarUrl: other.avatarUrl,
          trade: other.workerProfile?.trade ?? null,
        },
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              appointmentRequest: lastMessage.appointmentRequest,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
        unreadCount: c._count.messages,
        sortKey: (lastMessage ? lastMessage.createdAt : c.createdAt).getTime(),
      };
    })
    .sort((a, b) => b.sortKey - a.sortKey)
    .map(({ sortKey, ...rest }) => rest);

  res.status(200).json({ conversations: result });
}

export async function listMessages(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const page = Math.max(1, Math.floor(Number(req.query.page) || 1));
  const limit = Math.min(100, Math.max(1, Math.floor(Number(req.query.limit) || 50)));

  // Page 1 returns the most recent `limit` messages; higher pages walk
  // further back in history. Each page is reversed to ascending order so
  // the client can render it top-to-bottom without re-sorting.
  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: { jobOffer: true, appointmentRequest: true },
  });

  res.status(200).json({ messages: messages.reverse(), page, limit });
}

const sendMessageSchema = z.object({
  content: z.string().trim().min(1).max(2000),
});

export async function sendMessage(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = sendMessageSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { id } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const message = await prisma.message.create({
    data: { conversationId: id, senderId: userId, content: parseResult.data.content },
  });

  res.status(201).json(message);
}

export async function markConversationRead(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const { id } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const result = await prisma.message.updateMany({
    where: { conversationId: id, senderId: { not: userId }, readAt: null },
    data: { readAt: new Date() },
  });

  res.status(200).json({ markedRead: result.count });
}

export async function sendImageMessage(req: AuthenticatedRequest, res: Response): Promise<void> {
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

  const { id } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const imageUrl = await uploadBuffer(file.buffer, 'chat-images');

  const message = await prisma.message.create({
    data: { conversationId: id, senderId: userId, imageUrl },
  });

  res.status(201).json(message);
}
