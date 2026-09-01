import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  createBooking,
  listMyBookings,
  listWorkerJobs,
  getBooking,
  cancelBooking,
  acceptBooking,
  declineBooking,
  completeBooking,
  rescheduleBooking,
  acceptRescheduleBooking,
  declineRescheduleBooking,
} from '../controllers/bookings.controller';
import { submitReview, submitWorkerReview } from '../controllers/reviews.controller';

export const bookingsRouter = Router();

bookingsRouter.post('/', requireAuth, asyncHandler(createBooking));
bookingsRouter.get('/mine', requireAuth, asyncHandler(listMyBookings));
bookingsRouter.get('/worker/mine', requireAuth, asyncHandler(listWorkerJobs));
bookingsRouter.get('/:id', requireAuth, asyncHandler(getBooking));
bookingsRouter.post('/:id/cancel', requireAuth, asyncHandler(cancelBooking));
bookingsRouter.post('/:id/accept', requireAuth, asyncHandler(acceptBooking));
bookingsRouter.post('/:id/decline', requireAuth, asyncHandler(declineBooking));
bookingsRouter.post('/:id/complete', requireAuth, asyncHandler(completeBooking));
bookingsRouter.post('/:id/reschedule', requireAuth, asyncHandler(rescheduleBooking));
bookingsRouter.post('/:id/accept-reschedule', requireAuth, asyncHandler(acceptRescheduleBooking));
bookingsRouter.post('/:id/decline-reschedule', requireAuth, asyncHandler(declineRescheduleBooking));
bookingsRouter.post('/:id/review', requireAuth, asyncHandler(submitReview));
bookingsRouter.post('/:id/worker-review', requireAuth, asyncHandler(submitWorkerReview));

