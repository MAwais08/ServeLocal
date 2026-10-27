import { Router, Request, Response, NextFunction } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  createWorkerProfile,
  getWorkerProfile,
  searchWorkers,
  uploadGovId,
  uploadInsurance,
  listBlockedDates,
  addBlockedDate,
  removeBlockedDate,
  getVacationMode,
  setVacationMode,
  listWorkingHours,
  setWorkingHours,
  getEarnings,
  getWorkerAvailability,
} from '../controllers/workers.controller';
import { listWorkerReviews, listWorkerReviewSummary } from '../controllers/reviews.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 10 * 1024 * 1024 } });

const docUploadMiddleware = (req: Request, res: Response, next: NextFunction) => {
  upload.fields([
    { name: 'file', maxCount: 1 },
    { name: 'document', maxCount: 1 },
    { name: 'idDoc', maxCount: 1 },
    { name: 'insuranceDoc', maxCount: 1 },
    { name: 'avatar', maxCount: 1 },
  ])(req, res, (err) => {
    if (err) return next(err);
    const files = req.files as { [fieldname: string]: Express.Multer.File[] } | undefined;
    if (files) {
      for (const field of ['file', 'document', 'idDoc', 'insuranceDoc', 'avatar']) {
        if (files[field] && files[field].length > 0) {
          req.file = files[field][0];
          break;
        }
      }
    }
    next();
  });
};

export const workersRouter = Router();

workersRouter.get('/search', asyncHandler(searchWorkers));
workersRouter.get('/:id/availability', asyncHandler(getWorkerAvailability));
workersRouter.post('/profile', requireAuth, asyncHandler(createWorkerProfile));
workersRouter.post('/me/id', requireAuth, docUploadMiddleware, asyncHandler(uploadGovId));
workersRouter.post('/me/insurance', requireAuth, docUploadMiddleware, asyncHandler(uploadInsurance));
workersRouter.get('/me/blocked-dates', requireAuth, asyncHandler(listBlockedDates));
workersRouter.post('/me/blocked-dates', requireAuth, asyncHandler(addBlockedDate));
workersRouter.delete('/me/blocked-dates/:date', requireAuth, asyncHandler(removeBlockedDate));
workersRouter.get('/me/vacation-mode', requireAuth, asyncHandler(getVacationMode));
workersRouter.patch('/me/vacation-mode', requireAuth, asyncHandler(setVacationMode));
workersRouter.get('/me/working-hours', requireAuth, asyncHandler(listWorkingHours));
workersRouter.patch('/me/working-hours', requireAuth, asyncHandler(setWorkingHours));
workersRouter.get('/me/earnings', requireAuth, asyncHandler(getEarnings));
workersRouter.get('/profile/:userId', asyncHandler(getWorkerProfile));
workersRouter.get('/:workerId/reviews', asyncHandler(listWorkerReviews));
workersRouter.get('/:workerId/reviews/summary', asyncHandler(listWorkerReviewSummary));
