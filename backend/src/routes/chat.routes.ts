import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
  sendImageMessage,
} from '../controllers/chat.controller';
import { sendQuote } from '../controllers/quotes.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

export const chatRouter = Router();

chatRouter.post('/start', requireAuth, asyncHandler(startConversation));
chatRouter.get('/', requireAuth, asyncHandler(listConversations));
chatRouter.get('/:id/messages', requireAuth, asyncHandler(listMessages));
chatRouter.post('/:id/messages', requireAuth, asyncHandler(sendMessage));
chatRouter.post('/:id/messages/image', requireAuth, upload.single('file'), asyncHandler(sendImageMessage));
chatRouter.post('/:id/read', requireAuth, asyncHandler(markConversationRead));
chatRouter.post('/:id/quotes', requireAuth, asyncHandler(sendQuote));
