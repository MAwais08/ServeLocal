import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';
import { uploadBuffer } from '../services/cloudinary.service';
import { notify } from '../services/notifications.service';

const startConversationSchema = z.object({
  otherUserId: z.string().uuid(),
});

async function getUserInfo(userId: string) {
  const client = await prisma.client.findUnique({ where: { id: userId } });
  if (client) {
    return { id: client.id, fullName: client.fullName, avatarUrl: client.avatarUrl, trade: null };
  }
  const worker = await prisma.worker.findUnique({ where: { id: userId } });
  if (worker) {
    return { id: worker.id, fullName: worker.fullName, avatarUrl: worker.avatarUrl, trade: worker.trade };
  }
  return null;
}

export async function startConversation(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  if (req.user?.role === 'ADMIN') {
    res.status(400).json({ error: 'Admin accounts cannot start conversations' });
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

  const otherUser = await getUserInfo(otherUserId);
  if (!otherUser) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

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
      messages: {
        orderBy: { createdAt: 'desc' },
        take: 1,
        include: {
          jobOffer: true,
          appointmentRequest: true,
          quote: {
            include: {
              booking: {
                select: { id: true, status: true },
              },
              jobPost: { select: { title: true, description: true } },
            },
          },
        },
      },
      _count: { select: { messages: { where: { senderId: { not: userId }, readAt: null } } } },
    },
  });

  const result = await Promise.all(
    conversations.map(async (c) => {
      const otherId = c.participantOneId === userId ? c.participantTwoId : c.participantOneId;
      const other = (await getUserInfo(otherId)) ?? { id: otherId, fullName: 'User', avatarUrl: null, trade: null };
      const lastMessage = c.messages[0] ?? null;
      return {
        id: c.id,
        otherParticipant: other,
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              jobOffer: lastMessage.jobOffer,
              appointmentRequest: lastMessage.appointmentRequest,
              quote: lastMessage.quote
                ? {
                    ...lastMessage.quote,
                    price: lastMessage.quote.price.toString(),
                    hasBooking: !!lastMessage.quote.booking,
                    bookingId: lastMessage.quote.booking?.id ?? null,
                    bookingStatus: lastMessage.quote.booking?.status ?? null,
                  }
                : null,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
        unreadCount: c._count.messages,
        sortKey: (lastMessage ? lastMessage.createdAt : c.createdAt).getTime(),
      };
    })
  );

  result.sort((a, b) => b.sortKey - a.sortKey);
  const formatted = result.map(({ sortKey, ...rest }) => rest);

  res.status(200).json({ conversations: formatted });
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

  const messages = await prisma.message.findMany({
    where: { conversationId: id },
    orderBy: { createdAt: 'desc' },
    skip: (page - 1) * limit,
    take: limit,
    include: {
      jobOffer: true,
      appointmentRequest: true,
      quote: {
        include: {
          booking: {
            select: { id: true, status: true },
          },
          jobPost: { select: { title: true, description: true } },
        },
      },
    },
  });

  const formattedMessages = messages.reverse().map((m) => {
    if (!m.quote) return m;
    return {
      ...m,
      quote: {
        ...m.quote,
        price: m.quote.price.toString(),
        hasBooking: !!m.quote.booking,
        bookingId: m.quote.booking?.id ?? null,
        bookingStatus: m.quote.booking?.status ?? null,
      },
    };
  });

  res.status(200).json({ messages: formattedMessages, page, limit });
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

  void notifyNewMessage(conversation, userId, parseResult.data.content);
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

  void notifyNewMessage(conversation, userId, 'Sent you a photo');
  res.status(201).json(message);
}

// Runs after the response is sent; a failed lookup or push must never fail the message itself.
function notifyNewMessage(
  conversation: { id: string; participantOneId: string; participantTwoId: string },
  senderId: string,
  preview: string
): Promise<void> {
  const recipientId = conversation.participantOneId === senderId ? conversation.participantTwoId : conversation.participantOneId;
  return (async () => {
    const sender =
      (await prisma.client.findUnique({ where: { id: senderId }, select: { fullName: true } })) ??
      (await prisma.worker.findUnique({ where: { id: senderId }, select: { fullName: true } }));
    await notify(recipientId, {
      type: 'new_message',
      title: sender?.fullName ?? 'New message',
      body: preview.length > 120 ? `${preview.slice(0, 117)}...` : preview,
      data: { conversationId: conversation.id, senderId },
    });
  })().catch((error) => console.warn('[notifyNewMessage]', error));
}
