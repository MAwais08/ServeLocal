import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import { createJobPost, listJobBoard, listMyJobPosts, getJobPost, cancelJobPost } from '../controllers/jobPosts.controller';
import { sendOffer } from '../controllers/jobOffers.controller';

export const jobPostsRouter = Router();

jobPostsRouter.post('/', requireAuth, asyncHandler(createJobPost));
jobPostsRouter.get('/', requireAuth, asyncHandler(listJobBoard));
jobPostsRouter.get('/my-jobs', requireAuth, asyncHandler(listMyJobPosts));
jobPostsRouter.get('/:id', requireAuth, asyncHandler(getJobPost));
jobPostsRouter.post('/:id/cancel', requireAuth, asyncHandler(cancelJobPost));
jobPostsRouter.post('/:id/offers', requireAuth, asyncHandler(sendOffer));
