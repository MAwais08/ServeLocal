import { Router, Request, Response, NextFunction } from 'express';
import multer from 'multer';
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
  startBooking,
  completeBooking,
  rescheduleBooking,
  acceptRescheduleBooking,
  declineRescheduleBooking,
  uploadBookingPhoto,
} from '../controllers/bookings.controller';
import { submitReview, submitWorkerReview } from '../controllers/reviews.controller';

const photoUpload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 10 * 1024 * 1024 } });
const photoUploadMiddleware = (req: Request, res: Response, next: NextFunction) => {
  photoUpload.fields([
    { name: 'file', maxCount: 1 },
    { name: 'photo', maxCount: 1 },
    { name: 'image', maxCount: 1 },
  ])(req, res, (err) => {
    if (err) return next(err);
    const files = req.files as { [fieldname: string]: Express.Multer.File[] } | undefined;
    if (files) {
      for (const field of ['file', 'photo', 'image']) {
        if (files[field] && files[field].length > 0) {
          req.file = files[field][0];
          break;
        }
      }
    }
    next();
  });
};

export const bookingsRouter = Router();

bookingsRouter.post('/', requireAuth, asyncHandler(createBooking));
bookingsRouter.post('/photos', requireAuth, photoUploadMiddleware, asyncHandler(uploadBookingPhoto));
bookingsRouter.get('/mine', requireAuth, asyncHandler(listMyBookings));
bookingsRouter.get('/worker/mine', requireAuth, asyncHandler(listWorkerJobs));
bookingsRouter.get('/:id', requireAuth, asyncHandler(getBooking));
bookingsRouter.post('/:id/cancel', requireAuth, asyncHandler(cancelBooking));
bookingsRouter.post('/:id/accept', requireAuth, asyncHandler(acceptBooking));
bookingsRouter.post('/:id/decline', requireAuth, asyncHandler(declineBooking));
bookingsRouter.post('/:id/start', requireAuth, asyncHandler(startBooking));
bookingsRouter.post('/:id/complete', requireAuth, asyncHandler(completeBooking));
bookingsRouter.post('/:id/reschedule', requireAuth, asyncHandler(rescheduleBooking));
bookingsRouter.post('/:id/accept-reschedule', requireAuth, asyncHandler(acceptRescheduleBooking));
bookingsRouter.post('/:id/decline-reschedule', requireAuth, asyncHandler(declineRescheduleBooking));
bookingsRouter.post('/:id/review', requireAuth, asyncHandler(submitReview));
bookingsRouter.post('/:id/worker-review', requireAuth, asyncHandler(submitWorkerReview));
