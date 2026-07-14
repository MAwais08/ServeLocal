import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { createWorkerProfile, getWorkerProfile, searchWorkers } from '../controllers/workers.controller';
import { listWorkerReviews } from '../controllers/reviews.controller';

export const workersRouter = Router();

workersRouter.get('/search', asyncHandler(searchWorkers));
workersRouter.post('/profile', requireAuth, asyncHandler(createWorkerProfile));
workersRouter.get('/profile/:userId', asyncHandler(getWorkerProfile));
workersRouter.get('/:workerId/reviews', asyncHandler(listWorkerReviews));
