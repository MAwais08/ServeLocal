import { Router } from 'express';
import { asyncHandler } from '../middleware/asyncHandler';
import { listClientReviews, listClientReviewSummary } from '../controllers/reviews.controller';

export const clientsRouter = Router();

clientsRouter.get('/:clientId/reviews', asyncHandler(listClientReviews));
clientsRouter.get('/:clientId/reviews/summary', asyncHandler(listClientReviewSummary));
