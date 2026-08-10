import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { acceptQuote, declineQuote } from '../controllers/quotes.controller';

export const quotesRouter = Router();

quotesRouter.post('/:id/accept', requireAuth, asyncHandler(acceptQuote));
quotesRouter.post('/:id/decline', requireAuth, asyncHandler(declineQuote));
