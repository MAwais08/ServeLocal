import { Router, Request, Response, NextFunction } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { asyncHandler } from '../middleware/asyncHandler';
import {
  createGig,
  getMyGigs,
  listGigs,
  getGig,
  updateGig,
  deleteGig,
  uploadGigPhoto,
} from '../controllers/gigs.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

const gigPhotoUploadMiddleware = (req: Request, res: Response, next: NextFunction) => {
  upload.fields([
    { name: 'file', maxCount: 1 },
    { name: 'photo', maxCount: 1 },
    { name: 'image', maxCount: 1 },
    { name: 'avatar', maxCount: 1 },
  ])(req, res, (err) => {
    if (err) return next(err);
    const files = req.files as { [fieldname: string]: Express.Multer.File[] } | undefined;
    if (files) {
      for (const field of ['file', 'photo', 'image', 'avatar']) {
        if (files[field] && files[field].length > 0) {
          req.file = files[field][0];
          break;
        }
      }
    }
    next();
  });
};

export const gigsRouter = Router();

gigsRouter.get('/', asyncHandler(listGigs));
gigsRouter.get('/me', requireAuth, asyncHandler(getMyGigs));
gigsRouter.post('/', requireAuth, asyncHandler(createGig));
gigsRouter.post('/photos', requireAuth, gigPhotoUploadMiddleware, asyncHandler(uploadGigPhoto));
gigsRouter.get('/:id', asyncHandler(getGig));
gigsRouter.patch('/:id', requireAuth, asyncHandler(updateGig));
gigsRouter.delete('/:id', requireAuth, asyncHandler(deleteGig));
